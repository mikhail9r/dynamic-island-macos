internal import AppKit
import Foundation
import Combine
import AVFoundation

final class ScreenshotMonitorService {
    var onScreenshotCaptured: ((NSImage, NSImage, URL?, String) -> Void)?
    var onScreenRecordingCaptured: ((URL, NSImage, String) -> Void)?
    
    private(set) var userTargetDirectoryURL: URL = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first ?? URL(fileURLWithPath: NSHomeDirectory())
    
    private var originalScreenshotLocation: String?
    private var originalThumbnailSetting: Bool?
    private var overridesThumbnail = false
    private var fileWatcherTimer: Timer?
    private var knownFilePaths = Set<String>()
    private(set) var decodingPaths = Set<String>()
    private var failedDecodePaths = Set<String>()
    private let stagingDirectoryOverride: URL?
    private var isMonitoring = false
    private let fileManager = FileManager.default
    
    init(stagingDirectoryURL: URL? = nil) {
        self.stagingDirectoryOverride = stagingDirectoryURL
    }
    
    deinit {
        stopMonitoring()
    }
    
    func startMonitoring(disableSystemThumbnail: Bool = true) {
        if isMonitoring {
            updateThumbnailOverride(disableSystemThumbnail)
            return
        }
        
        self.originalScreenshotLocation = Self.getSystemScreenshotLocation()
        self.userTargetDirectoryURL = computeUserTargetDirectoryURL()
        
        let stagingDir = rawStagingDirectoryURL()
        do {
            try fileManager.createDirectory(at: stagingDir, withIntermediateDirectories: true)
        } catch {
            return
        }
        isMonitoring = true
        knownFilePaths.removeAll()
        failedDecodePaths.removeAll()
        primeBaseline()
        updateThumbnailOverride(disableSystemThumbnail)
        Self.setSystemScreenshotLocation(stagingDir.path)
        
        fileWatcherTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            self?.scanForNewScreenshots()
            self?.scanTargetDirectoryForRecordings()
        }
    }
    
    func stopMonitoring() {
        guard isMonitoring else { return }
        isMonitoring = false
        fileWatcherTimer?.invalidate()
        fileWatcherTimer = nil
        
        updateThumbnailOverride(false)
        let stagingPath = rawStagingDirectoryURL().path
        if Self.getSystemScreenshotLocation() == stagingPath {
            Self.setSystemScreenshotLocation(originalScreenshotLocation == stagingPath ? nil : originalScreenshotLocation)
        }
    }
    
    func rawStagingDirectoryURL() -> URL {
        if let stagingDirectoryOverride {
            return stagingDirectoryOverride
        }
        let caches = fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first ?? fileManager.temporaryDirectory
        return caches.appendingPathComponent("dev.kett.dynamicisland/RawScreenshots")
    }
    
    private func computeUserTargetDirectoryURL() -> URL {
        if let customPath = UserDefaults.standard.string(forKey: "settings.screenshot.savePath"), !customPath.isEmpty {
            let expanded = (customPath as NSString).expandingTildeInPath
            return URL(fileURLWithPath: expanded)
        }
        let desktop = fileManager.urls(for: .desktopDirectory, in: .userDomainMask).first ?? URL(fileURLWithPath: NSHomeDirectory())
        guard let original = originalScreenshotLocation, !original.isEmpty else {
            return desktop
        }
        let expanded = (original as NSString).expandingTildeInPath
        if expanded.contains("dev.kett.dynamicisland") || expanded.contains("RawScreenshots") {
            return desktop
        }
        return URL(fileURLWithPath: expanded)
    }
    
    private func computeScreenRecordingTargetDirectoryURL() -> URL {
        if let customPath = UserDefaults.standard.string(forKey: "settings.screenRecording.savePath"), !customPath.isEmpty {
            let expanded = (customPath as NSString).expandingTildeInPath
            return URL(fileURLWithPath: expanded)
        }
        return computeUserTargetDirectoryURL()
    }
    
    private func uniqueURL(for targetURL: URL) -> URL {
        guard fileManager.fileExists(atPath: targetURL.path) else { return targetURL }
        
        let dir = targetURL.deletingLastPathComponent()
        let ext = targetURL.pathExtension
        let baseName = targetURL.deletingPathExtension().lastPathComponent
        
        var counter = 1
        var candidateURL = targetURL
        while fileManager.fileExists(atPath: candidateURL.path) {
            let newName = ext.isEmpty ? "\(baseName) (\(counter))" : "\(baseName) (\(counter)).\(ext)"
            candidateURL = dir.appendingPathComponent(newName)
            counter += 1
        }
        return candidateURL
    }
    
    private func primeBaseline() {
        let dir = rawStagingDirectoryURL()
        if let urls = try? fileManager.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles]) {
            for url in urls {
                knownFilePaths.insert(url.path)
            }
        }

        let targetDir = computeScreenRecordingTargetDirectoryURL()
        if let urls = try? fileManager.contentsOfDirectory(at: targetDir, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles]) {
            for url in urls {
                knownFilePaths.insert(url.path)
            }
        }
    }
    
    func scanNow() {
        scanForNewScreenshots()
        scanTargetDirectoryForRecordings()
    }

    func scanForNewScreenshots() {
        let dir = rawStagingDirectoryURL()
        guard let urls = try? fileManager.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: [.contentModificationDateKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else { return }
        
        let now = Date()
        var imageCandidates: [URL] = []
        for url in urls {
            let path = url.path
            guard !knownFilePaths.contains(path), !decodingPaths.contains(path) else { continue }
            
            let filename = url.lastPathComponent
            let lower = filename.lowercased()
            
            if lower.hasSuffix(".mov") || lower.hasSuffix(".mp4") || lower.contains("screen recording") || lower.contains("запись экрана") {
                guard let resourceValues = try? url.resourceValues(forKeys: [.isRegularFileKey]),
                      resourceValues.isRegularFile == true else { continue }
                
                let targetDir = computeScreenRecordingTargetDirectoryURL()
                try? fileManager.createDirectory(at: targetDir, withIntermediateDirectories: true)
                let destinationURL = uniqueURL(for: targetDir.appendingPathComponent(filename))
                do {
                    try fileManager.moveItem(at: url, to: destinationURL)
                    knownFilePaths.insert(path)
                    knownFilePaths.insert(destinationURL.path)

                    deliverRecording(at: destinationURL)
                } catch {

                }
                continue
            }
            
            guard let resourceValues = try? url.resourceValues(forKeys: [.contentModificationDateKey, .isRegularFileKey]),
                  resourceValues.isRegularFile == true,
                  let modDate = resourceValues.contentModificationDate,
                  now.timeIntervalSince(modDate) < 10.0 else {
                knownFilePaths.insert(path)
                failedDecodePaths.remove(path)
                continue
            }
            
            if ["png", "jpg", "jpeg", "heic", "tiff", "tif", "gif", "pdf"].contains(url.pathExtension.lowercased()) {
                if (isMonitoring && !overridesThumbnail) || lower.hasSuffix(".pdf") {
                    let destination = uniqueURL(for: userTargetDirectoryURL.appendingPathComponent(filename))
                    do {
                        try fileManager.createDirectory(at: userTargetDirectoryURL, withIntermediateDirectories: true)
                        try fileManager.moveItem(at: url, to: destination)
                        knownFilePaths.insert(destination.path)
                    } catch {
                        continue
                    }
                    continue
                }
                imageCandidates.append(url)
            }
        }

        guard let url = imageCandidates.first(where: { !failedDecodePaths.contains($0.path) }) ?? imageCandidates.first else {
            return
        }
        startDecoding(url)
    }

    private func startDecoding(_ url: URL) {
        let path = url.path
        let filename = url.lastPathComponent
        decodingPaths.insert(path)
        let previewMaxPixelSize = ScreenshotImageLoader.previewMaxPixelSize
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let loaded = ScreenshotImageLoader.load(contentsOf: url, previewMaxPixelSize: previewMaxPixelSize)
            DispatchQueue.main.async {
                guard let self else { return }
                self.decodingPaths.remove(path)
                guard let loaded else {
                    self.failedDecodePaths.insert(path)
                    return
                }
                self.failedDecodePaths.remove(path)
                self.knownFilePaths.insert(path)
                self.onScreenshotCaptured?(loaded.image, loaded.preview, url, filename)
            }
        }
    }

    private func scanTargetDirectoryForRecordings() {
        let targetDir = computeScreenRecordingTargetDirectoryURL()
        guard targetDir != rawStagingDirectoryURL() else { return }
        guard let urls = try? fileManager.contentsOfDirectory(
            at: targetDir,
            includingPropertiesForKeys: [.contentModificationDateKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else { return }

        let now = Date()
        for url in urls {
            let path = url.path
            guard !knownFilePaths.contains(path) else { continue }

            let filename = url.lastPathComponent
            let lower = filename.lowercased()
            guard (lower.hasSuffix(".mov") || lower.hasSuffix(".mp4")),
                  lower.contains("screen recording") || lower.contains("запись экрана") else {
                continue
            }

            guard let resourceValues = try? url.resourceValues(forKeys: [.contentModificationDateKey, .isRegularFileKey]),
                  resourceValues.isRegularFile == true,
                  let modDate = resourceValues.contentModificationDate,
                  now.timeIntervalSince(modDate) < 15.0 else {
                knownFilePaths.insert(path)
                continue
            }

            guard let fileHandle = try? FileHandle(forReadingFrom: url) else {
                continue
            }
            try? fileHandle.close()

            knownFilePaths.insert(path)

            deliverRecording(at: url)
        }
    }

    private func deliverRecording(at url: URL) {
        Task { @MainActor [weak self] in
            let thumbnail = await Self.generateVideoThumbnail(for: url) ?? NSWorkspace.shared.icon(forFile: url.path)
            self?.onScreenRecordingCaptured?(url, thumbnail, url.lastPathComponent)
        }
    }

    static func generateVideoThumbnail(for url: URL) async -> NSImage? {
        let asset = AVURLAsset(url: url)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 800, height: 800)

        let times = [
            CMTime(seconds: 0.5, preferredTimescale: 600),
            CMTime.zero,
            CMTime(seconds: 0.1, preferredTimescale: 600)
        ]

        for time in times {
            if let cgImage = try? await generator.image(at: time).image {
                return NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
            }
        }

        return nil
    }
    
    func markPathAsKnown(_ path: String) {
        knownFilePaths.insert(path)
    }
    

    private func updateThumbnailOverride(_ disabled: Bool) {
        guard disabled != overridesThumbnail else { return }
        let key = "show-thumbnail" as CFString
        let domain = "com.apple.screencapture" as CFString
        let current = CFPreferencesCopyValue(key, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost) as? Bool
        overridesThumbnail = disabled
        if disabled {
            originalThumbnailSetting = current
        } else if current != false {
            return
        }
        let value: Bool? = disabled ? false : originalThumbnailSetting
        CFPreferencesSetValue(key, value.map { $0 as CFBoolean }, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        CFPreferencesAppSynchronize(domain)
    }
    
    static func getSystemScreenshotLocation() -> String? {
        let key = "location" as CFString
        let domain = "com.apple.screencapture" as CFString
        return CFPreferencesCopyAppValue(key, domain) as? String
    }
    
    static func setSystemScreenshotLocation(_ path: String?) {
        let key = "location" as CFString
        let domain = "com.apple.screencapture" as CFString
        if let path = path {
            let expanded = (path as NSString).expandingTildeInPath
            CFPreferencesSetValue(key, expanded as CFString, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        } else {
            CFPreferencesSetValue(key, nil, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        }
        CFPreferencesAppSynchronize(domain)
        
        let task = Process()
        task.launchPath = "/usr/bin/killall"
        task.arguments = ["SystemUIServer"]
        try? task.run()
    }
}
