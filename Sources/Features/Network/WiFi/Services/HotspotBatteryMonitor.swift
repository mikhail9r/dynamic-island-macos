import Foundation
import Combine

final class HotspotBatteryMonitor: NSObject, ObservableObject {
    static let shared = HotspotBatteryMonitor()
    
    private var session: NSObject?
    private var isBrowsing = false
    @Published private(set) var currentBatteryLevel: Int?
    var onBatteryLevelChange: ((Int) -> Void)?

    override init() {
        super.init()
        setupSession()
    }

    deinit {
        stopBrowsing()
    }

    private func setupSession() {
        guard let bundle = Bundle(path: "/System/Library/PrivateFrameworks/Sharing.framework") else {
            return
        }
        bundle.load()
        guard let sessionClass = NSClassFromString("SFRemoteHotspotSession") as? NSObject.Type else {
            return
        }
        let sess = sessionClass.init()
        guard sess.responds(to: NSSelectorFromString("setDelegate:")),
              sess.responds(to: NSSelectorFromString("startBrowsing")),
              sess.responds(to: NSSelectorFromString("stopBrowsing")) else { return }
        sess.setValue(self, forKey: "delegate")
        self.session = sess
    }

    func startBrowsing() {
        guard let session else { return }
        guard !isBrowsing else { return }
        isBrowsing = true
        session.perform(NSSelectorFromString("startBrowsing"))
    }

    func stopBrowsing() {
        guard let session = session else { return }
        guard isBrowsing else { return }
        isBrowsing = false
        session.perform(NSSelectorFromString("stopBrowsing"))
    }

    func resetBatteryLevel() {
        currentBatteryLevel = nil
    }

    @objc func session(_ session: AnyObject, updatedFoundDevices devices: [NSObject]) {
        for device in devices {
            guard device.responds(to: NSSelectorFromString("batteryLife")) else { continue }
            let battery = (device.value(forKey: "batteryLife") as? NSNumber)?.intValue
            if let battery, (0...100).contains(battery) {
                DispatchQueue.main.async { [weak self] in
                    guard let self = self, self.isBrowsing else { return }
                    self.currentBatteryLevel = battery
                    self.onBatteryLevelChange?(battery)
                }
                break
            }
        }
    }
}
