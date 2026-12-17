import Foundation
import Network
import CoreWLAN
import SystemConfiguration

final class WifiMonitor: NSObject, WifiMonitoring, CWEventDelegate {
    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "WifiMonitorQueue")
    private let vpnOnly: Bool
    private let hotspotBatteryMonitor: HotspotBatteryMonitor?
    
    var onStatusChange: ((_ wifi: Bool, _ hotspot: Bool, _ vpn: Bool) -> Void)?
    var onHotspotBatteryChange: ((Int) -> Void)?
    private(set) var currentWiFiName: String?
    private(set) var currentVPNName: String?
    private(set) var isInternetAvailable = true
    private(set) var currentWiFiSignalLevel: Double = 1
    var currentHotspotBatteryLevel: Int? {
        hotspotBatteryMonitor?.currentBatteryLevel
    }

    init(vpnOnly: Bool = false) {
        self.vpnOnly = vpnOnly
        hotspotBatteryMonitor = vpnOnly ? nil : .shared
        super.init()
        hotspotBatteryMonitor?.onBatteryLevelChange = { [weak self] level in
            self?.onHotspotBatteryChange?(level)
        }
    }

    deinit {
        stopMonitoring()
    }

    func startMonitoring() {
        if !vpnOnly {
            let client = CWWiFiClient.shared()
            client.delegate = self
            try? client.startMonitoringEvent(with: .ssidDidChange)
            try? client.startMonitoringEvent(with: .linkDidChange)
            try? client.startMonitoringEvent(with: .bssidDidChange)
            try? client.startMonitoringEvent(with: .powerDidChange)
        }

        monitor.pathUpdateHandler = { [weak self] path in
            self?.updateStatus(path: path)
        }
        monitor.start(queue: queue)
    }

    private func updateStatus(path: NWPath) {
        let hasInternetConnection = path.status == .satisfied
        let isWifi = !vpnOnly && hasInternetConnection && path.usesInterfaceType(.wifi)
        let isHotspot = isWifi && (path.isExpensive || isConnectedToTetherDevice())
        
        let isVpn = hasInternetConnection && path.availableInterfaces.contains { interface in
            let name = interface.name.lowercased()
            return name.hasPrefix("utun") || name.hasPrefix("ipsec") || name.hasPrefix("ppp")
        }

        let wifiName = resolveWiFiName(isConnected: isWifi && !isHotspot)
        let wifiSignalLevel = resolveWiFiSignalLevel(isConnected: isWifi && !isHotspot)
        let vpnName = vpnOnly ? resolveVPNName(isConnected: isVpn) : nil

        DispatchQueue.main.async {
            if isHotspot {
                self.hotspotBatteryMonitor?.startBrowsing()
            } else {
                self.hotspotBatteryMonitor?.stopBrowsing()
                self.hotspotBatteryMonitor?.resetBatteryLevel()
            }
            self.currentWiFiName = wifiName
            self.currentWiFiSignalLevel = wifiSignalLevel
            self.currentVPNName = vpnName
            self.isInternetAvailable = hasInternetConnection
            self.onStatusChange?(isWifi && !isHotspot, isHotspot, isVpn)
        }
    }

    func stopMonitoring() {
        monitor.pathUpdateHandler = nil
        monitor.cancel()
        guard let hotspotBatteryMonitor else { return }
        let client = CWWiFiClient.shared()
        if client.delegate === self {
            try? client.stopMonitoringEvent(with: .ssidDidChange)
            try? client.stopMonitoringEvent(with: .linkDidChange)
            try? client.stopMonitoringEvent(with: .bssidDidChange)
            try? client.stopMonitoringEvent(with: .powerDidChange)
            client.delegate = nil
        }
        hotspotBatteryMonitor.stopBrowsing()
        hotspotBatteryMonitor.resetBatteryLevel()
    }

    func ssidDidChangeForWiFiInterface(withName interfaceName: String) {
        handleWiFiInterfaceChange()
    }

    func linkDidChangeForWiFiInterface(withName interfaceName: String) {
        handleWiFiInterfaceChange()
    }

    func bssidDidChangeForWiFiInterface(withName interfaceName: String) {
        handleWiFiInterfaceChange()
    }

    func powerStateDidChangeForWiFiInterface(withName interfaceName: String) {
        handleWiFiInterfaceChange()
    }

    private func handleWiFiInterfaceChange() {
        queue.async { [weak self] in
            guard let self = self else { return }
            self.updateStatus(path: self.monitor.currentPath)
        }
        queue.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            guard let self = self else { return }
            self.updateStatus(path: self.monitor.currentPath)
        }
        queue.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            guard let self = self else { return }
            self.updateStatus(path: self.monitor.currentPath)
        }
    }

    private func isConnectedToTetherDevice() -> Bool {
        guard let interface = CWWiFiClient.shared().interface() else { return false }
        let sel = Selector(("lastTetherDeviceJoined"))
        guard interface.responds(to: sel),
              let tetherDevice = interface.perform(sel)?.takeUnretainedValue() as? NSObject,
              tetherDevice.responds(to: Selector(("deviceName"))) else {
            return false
        }
        if let deviceName = tetherDevice.value(forKey: "deviceName") as? String,
           let currentSSID = interface.ssid() {
            return deviceName == currentSSID
        }
        return false
    }

    private func resolveWiFiSignalLevel(isConnected: Bool) -> Double {
        guard isConnected,
              let interface = CWWiFiClient.shared().interface()
        else {
            return 0
        }

        let rssi = interface.rssiValue()

        guard rssi < 0 else {
            return 1
        }

        return min(max((Double(rssi) + 90) / 60, 0.08), 1)
    }

    private func resolveWiFiName(isConnected: Bool) -> String? {
        guard isConnected else { return nil }

        let name = CWWiFiClient.shared().interface()?.ssid()?.trimmingCharacters(in: .whitespacesAndNewlines)
        return name?.isEmpty == false ? name : nil
    }

    private func resolveVPNName(isConnected: Bool) -> String? {
        guard isConnected else { return nil }
        guard let store = SCDynamicStoreCreate(nil, "DynamicIsland.WifiMonitor" as CFString, nil, nil),
              let preferences = SCPreferencesCreate(nil, "DynamicIsland.WifiMonitor" as CFString, nil),
              let services = SCNetworkServiceCopyAll(preferences) as? [SCNetworkService] else {
            return nil
        }

        let activeServiceIDs = activeVPNServiceIDs(from: store)
        let activeServices = services.filter { service in
            guard let serviceID = SCNetworkServiceGetServiceID(service) as String? else {
                return false
            }

            return activeServiceIDs.contains(serviceID)
        }

        if let displayName = activeServices
            .compactMap(serviceDisplayName(for:))
            .first(where: { !$0.isEmpty }) {
            return displayName
        }

        return nil
    }

    private func activeVPNServiceIDs(from store: SCDynamicStore) -> Set<String> {
        let patterns = [
            "State:/Network/Service/.*/PPP",
            "State:/Network/Service/.*/IPSec",
            "State:/Network/Service/.*/VPN"
        ]

        return patterns.reduce(into: Set<String>()) { result, pattern in
            guard let keys = SCDynamicStoreCopyKeyList(store, pattern as CFString) as? [String] else {
                return
            }

            for key in keys {
                guard let serviceID = extractServiceID(from: key) else {
                    continue
                }

                result.insert(serviceID)
            }
        }
    }

    private func extractServiceID(from key: String) -> String? {
        let components = key.split(separator: "/")
        guard let serviceIndex = components.firstIndex(of: "Service"),
              components.indices.contains(serviceIndex + 1) else {
            return nil
        }

        return String(components[serviceIndex + 1])
    }

    private func serviceDisplayName(for service: SCNetworkService) -> String? {
        let name = (SCNetworkServiceGetName(service) as String?)?.trimmingCharacters(in: .whitespacesAndNewlines)
        return name?.isEmpty == false ? name : nil
    }
}

