import Foundation
internal import AppKit
import OSLog
import DiskArbitration
import IOKit

final class ExternalDrivesMonitor {

    private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "DynamicIsland", category: "ExternalDrivesMonitor")

    var onDriveEvent: ((ExternalDriveModel) -> Void)?

    private let daSession = DASessionCreate(kCFAllocatorDefault)
    private var observers: [NSObjectProtocol] = []
    private var knownVolumes: [String: (name: String, icon: NSImage?, isEjectable: Bool)] = [:]
    private let queue = DispatchQueue(label: "com.dynamicnotch.external-drives-monitor")

    deinit {
        stopMonitoring()
    }

    func startMonitoring() {
        guard observers.isEmpty else { return }

        let center = NSWorkspace.shared.notificationCenter

        let mountObserver = center.addObserver(
            forName: NSWorkspace.didMountNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            self?.handleVolumeMounted(notification)
        }

        let unmountObserver = center.addObserver(
            forName: NSWorkspace.didUnmountNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            self?.handleVolumeUnmounted(notification)
        }

        observers = [mountObserver, unmountObserver]
        logger.info("External drives monitoring started")
    }

    func stopMonitoring() {
        let center = NSWorkspace.shared.notificationCenter
        for observer in observers {
            center.removeObserver(observer)
        }
        observers.removeAll()
        logger.info("External drives monitoring stopped")
    }

    func ejectDrive(at url: URL, completion: ((Bool) -> Void)? = nil) {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            do {
                try NSWorkspace.shared.unmountAndEjectDevice(at: url)
                self?.logger.info("Successfully ejected drive at \(url.path)")
                DispatchQueue.main.async {
                    completion?(true)
                }
            } catch {
                self?.logger.error("Failed to eject drive at \(url.path): \(error.localizedDescription)")
                DispatchQueue.main.async {
                    completion?(false)
                }
            }
        }
    }

    func isExternalPortConnectedDevice(url: URL) -> Bool {
        guard url.isFileURL else { return false }

        let resourceKeys: Set<URLResourceKey> = [
            .volumeIsInternalKey
        ]
        if let values = try? url.resourceValues(forKeys: resourceKeys), values.volumeIsInternal == true {
            return false
        }

        let path = url.path
        if path == "/" || path.hasPrefix("/System") || path.hasPrefix("/private") {
            return false
        }

        guard let session = daSession ?? DASessionCreate(kCFAllocatorDefault) else {
            return false
        }

        guard let disk = DADiskCreateFromVolumePath(kCFAllocatorDefault, session, url as CFURL) else {
            return false
        }

        guard let desc = DADiskCopyDescription(disk) as? [String: Any] else {
            return false
        }

        if let isInternal = desc[kDADiskDescriptionDeviceInternalKey as String] as? Bool, isInternal {
            return false
        }

        if let isNetwork = desc[kDADiskDescriptionVolumeNetworkKey as String] as? Bool, isNetwork {
            return false
        }

        if let model = desc[kDADiskDescriptionDeviceModelKey as String] as? String,
           model.localizedCaseInsensitiveContains("Disk Image") {
            return false
        }

        if let protocolName = desc[kDADiskDescriptionDeviceProtocolKey as String] as? String {
            let lowerProto = protocolName.lowercased()
            if lowerProto.contains("virtual") || lowerProto.contains("disk image") || lowerProto.contains("apple fabric") {
                return false
            }
        }

        let media = DADiskCopyIOMedia(disk)
        guard media != IO_OBJECT_NULL else {
            return false
        }
        defer { IOObjectRelease(media) }

        var isExternalLocation = false
        var physicalInterconnect: String?

        let characteristicsKey = "Protocol Characteristics" as CFString
        if let characteristicsRef = IORegistryEntrySearchCFProperty(
            media,
            kIOServicePlane,
            characteristicsKey,
            kCFAllocatorDefault,
            IOOptionBits(kIORegistryIterateParents | kIORegistryIterateRecursively)
        ) as? [String: Any] {
            if let location = characteristicsRef["Physical Interconnect Location"] as? String {
                if location.caseInsensitiveCompare("External") == .orderedSame {
                    isExternalLocation = true
                }
            }
            if let interconnect = characteristicsRef["Physical Interconnect"] as? String {
                physicalInterconnect = interconnect
            }
        }

        if !isExternalLocation {
            let locationKey = "Physical Interconnect Location" as CFString
            if let locationRef = IORegistryEntrySearchCFProperty(
                media,
                kIOServicePlane,
                locationKey,
                kCFAllocatorDefault,
                IOOptionBits(kIORegistryIterateParents | kIORegistryIterateRecursively)
            ) as? String {
                if locationRef.caseInsensitiveCompare("External") == .orderedSame {
                    isExternalLocation = true
                }
            }
        }

        guard isExternalLocation else {
            return false
        }

        if let physicalInterconnect {
            let lower = physicalInterconnect.lowercased()
            if lower.contains("virtual") || lower.contains("file") || lower.contains("ram") {
                return false
            }
        }

        return true
    }

    private func handleVolumeMounted(_ notification: Notification) {
        guard let url = notification.userInfo?[NSWorkspace.volumeURLUserInfoKey] as? URL else {
            return
        }

        guard isExternalPortConnectedDevice(url: url) else {
            return
        }

        let keys: Set<URLResourceKey> = [
            .volumeNameKey,
            .volumeLocalizedNameKey,
            .volumeIsEjectableKey,
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityKey
        ]

        guard let resourceValues = try? url.resourceValues(forKeys: keys) else {
            return
        }

        let isEjectable = resourceValues.volumeIsEjectable ?? false
        let name = resourceValues.volumeLocalizedName ?? resourceValues.volumeName ?? url.lastPathComponent
        let total = Int64(resourceValues.volumeTotalCapacity ?? 0)
        let free = Int64(resourceValues.volumeAvailableCapacity ?? 0)
        let icon = NSWorkspace.shared.icon(forFile: url.path)

        knownVolumes[url.path] = (name: name, icon: icon, isEjectable: isEjectable)

        let model = ExternalDriveModel(
            id: url.path,
            name: name,
            volumeURL: url,
            totalBytes: total,
            freeBytes: free,
            isEjectable: isEjectable,
            eventType: .connected,
            icon: icon
        )

        logger.info("External drive mounted via port: \(name)")
        onDriveEvent?(model)
    }

    private func handleVolumeUnmounted(_ notification: Notification) {
        guard let url = notification.userInfo?[NSWorkspace.volumeURLUserInfoKey] as? URL else {
            return
        }

        guard let cached = knownVolumes.removeValue(forKey: url.path) else {
            return
        }

        guard cached.isEjectable else { return }

        let model = ExternalDriveModel(
            id: url.path,
            name: cached.name,
            volumeURL: nil,
            totalBytes: 0,
            freeBytes: 0,
            isEjectable: cached.isEjectable,
            eventType: .ejected,
            icon: cached.icon
        )

        logger.info("External drive safely unmounted: \(cached.name)")
        onDriveEvent?(model)
    }
}
