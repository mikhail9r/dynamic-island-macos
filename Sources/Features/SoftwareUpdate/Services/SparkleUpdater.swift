import Foundation
import Combine
internal import AppKit

final class AppUpdater: ObservableObject {
    static let shared = AppUpdater()

    @Published var canCheckForUpdates = false
    @Published var isCheckingForUpdates = false
    @Published var isUpdateAvailable = false
    @Published var latestVersionString = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    @Published var automaticallyChecksForUpdates = false {
        didSet { UserDefaults.standard.set(false, forKey: "automaticallyChecksForUpdates") }
    }

    private init() {
        UserDefaults.standard.set(false, forKey: "automaticallyChecksForUpdates")
    }

    func startPeriodicCheckTimer() {}
    func stopPeriodicCheckTimer() {}
    func checkForUpdates() {}
    func checkForUpdatesInBackground() {}
    func openDownloadPage() {}
}
