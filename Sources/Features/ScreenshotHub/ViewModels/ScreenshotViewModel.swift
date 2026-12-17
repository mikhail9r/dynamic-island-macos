internal import AppKit
import Combine
import QuickLookUI

@MainActor
final class ScreenshotViewModel: ObservableObject {
    @Published var activeScreenshot: ScreenshotModel?
    
    var onScreenshotReady: ((ScreenshotModel) -> Void)?
    var onScreenshotDismissed: (() -> Void)?
    var onScreenRecordingCaptured: ((URL, NSImage, String) -> Void)? {
        get { monitorService.onScreenRecordingCaptured }
        set { monitorService.onScreenRecordingCaptured = newValue }
    }
    
    func scanNow() {
        monitorService.scanNow()
    }
    
    var savedLocation: String {
        let dirURL = monitorService.userTargetDirectoryURL
        let name = fileManager.displayName(atPath: dirURL.path)
        return name.isEmpty ? dirURL.lastPathComponent : name
    }
    
    private(set) var isDropped = false
    private(set) var isDeleted = false
    private(set) var isSavedToDisk = false
    private(set) var isCopied = false
    
    private let monitorService: ScreenshotMonitorService
    private let ocrService: OCRService
    private let fileManager = FileManager.default
    
    init(monitorService: ScreenshotMonitorService? = nil,
         ocrService: OCRService? = nil) {
        self.monitorService = monitorService ?? ScreenshotMonitorService()
        self.ocrService = ocrService ?? .shared
        
        setupMonitoring()
    }
    
    func startMonitoring(disableSystemThumbnail: Bool = true) {
        monitorService.startMonitoring(disableSystemThumbnail: disableSystemThumbnail)
    }
    
    func stopMonitoring() {
        saveToDiskIfNeeded()
        monitorService.stopMonitoring()
    }
    
    func processNewScreenshot(image: NSImage, previewImage: NSImage? = nil, fileURL: URL?, fileName: String) {
        saveToDiskIfNeeded()
        
        isDropped = false
        isDeleted = false
        isSavedToDisk = false
        isCopied = false
        
        let stagingDir = monitorService.rawStagingDirectoryURL()
        try? fileManager.createDirectory(at: stagingDir, withIntermediateDirectories: true)
        
        let tempURL: URL
        if let originalURL = fileURL {
            tempURL = originalURL
        } else {
            let generatedTempURL = stagingDir.appendingPathComponent("Screenshot_\(UUID().uuidString).png")
            guard writePNG(image: image, to: generatedTempURL) else { return }
            monitorService.markPathAsKnown(generatedTempURL.path)
            tempURL = generatedTempURL
        }
        
        let targetDir = monitorService.userTargetDirectoryURL
        let name = fileURL?.lastPathComponent ?? (fileName.lowercased().hasSuffix(".png") ? fileName : "\(fileName).png")
        let targetURL = targetDir.appendingPathComponent(name)
        
        let model = ScreenshotModel(
            image: image,
            previewImage: previewImage ?? ScreenshotImageLoader.makePreview(
                from: image,
                maxPixelSize: ScreenshotImageLoader.previewMaxPixelSize
            ),
            fileURL: tempURL,
            tempFileURL: tempURL,
            targetDestinationURL: targetURL,
            fileName: fileName,
            recognizedText: "",
            isRecognizing: true,
            timestamp: Date()
        )
        
        self.activeScreenshot = model
        self.onScreenshotReady?(model)
        
        let ocrService = self.ocrService
        let ocrFileURL = fileManager.fileExists(atPath: tempURL.path) ? tempURL : nil
        Task { @MainActor [weak self] in
            let extractedText: String
            if let ocrFileURL {
                extractedText = await ocrService.recognizeText(at: ocrFileURL)
            } else {
                extractedText = await ocrService.recognizeText(in: image)
            }
            guard var current = self?.activeScreenshot, current.id == model.id else { return }
            current.recognizedText = extractedText
            current.isRecognizing = false
            self?.activeScreenshot = current
        }
    }
    
    func markAsDropped() {
        isDropped = true
    }
    
    func copyImageToClipboard() {
        guard let image = activeScreenshot?.image, let tiffData = image.tiffRepresentation else { return }
        
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        guard pasteboard.setData(tiffData, forType: .tiff) else { return }
        isCopied = true
        dismiss()
    }
    
    func showInFinder() {
        saveToDiskIfNeeded()
        guard isSavedToDisk, let targetURL = activeScreenshot?.targetDestinationURL,
              fileManager.fileExists(atPath: targetURL.path) else { return }
        
        NSWorkspace.shared.activateFileViewerSelecting([targetURL])
        if let finderApp = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").first {
            finderApp.activate()
        }
        dismiss()
    }
    
    func openEditingWindow() {
        saveToDiskIfNeeded()
        guard isSavedToDisk, let targetURL = activeScreenshot?.targetDestinationURL,
              fileManager.fileExists(atPath: targetURL.path) else { return }
        
        NSWorkspace.shared.open(targetURL)
        centerPreviewWindowOnScreen()
        dismiss()
    }
    
    private func centerPreviewWindowOnScreen() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            let script = """
            tell application "System Events"
                repeat with appName in {"Preview", "Просмотр", "QuickLook"}
                    if exists (process appName) then
                        tell process appName
                            if (count of windows) > 0 then
                                set win to window 1
                                set {w, h} to size of win
                                tell application "Finder"
                                    set screenBounds to bounds of window of desktop
                                    set screenW to item 3 of screenBounds
                                    set screenH to item 4 of screenBounds
                                end tell
                                set newX to (screenW - w) / 2
                                set newY to (screenH - h) / 2
                                set position of win to {newX, newY}
                                exit repeat
                            end if
                        end tell
                    end if
                end repeat
            end tell
            """
            if let appleScript = NSAppleScript(source: script) {
                var error: NSDictionary?
                appleScript.executeAndReturnError(&error)
            }
        }
        
        if let panel = QLPreviewPanel.shared(), QLPreviewPanel.sharedPreviewPanelExists() {
            panel.center()
        }
    }
    
    func makeItemProvider(for screenshot: ScreenshotModel) -> NSItemProvider {
        if let url = getFileURL(for: screenshot) {
            let provider = NSItemProvider(object: url as NSURL)
            provider.registerObject(screenshot.image, visibility: .all)
            return provider
        } else {
            return NSItemProvider(object: screenshot.image)
        }
    }
    
    private func getFileURL(for screenshot: ScreenshotModel) -> URL? {
        if isSavedToDisk, let target = screenshot.targetDestinationURL, fileManager.fileExists(atPath: target.path) {
            return target
        }
        if let tempURL = screenshot.tempFileURL, fileManager.fileExists(atPath: tempURL.path) {
            return tempURL
        }
        if let fileURL = screenshot.fileURL, fileManager.fileExists(atPath: fileURL.path) {
            return fileURL
        }
        let tempDir = fileManager.temporaryDirectory
        let tempURL = tempDir.appendingPathComponent("Screenshot_\(screenshot.id).png")
        return writePNG(image: screenshot.image, to: tempURL) ? tempURL : nil
    }
    
    func deleteScreenshot() {
        isDeleted = true
        if !isSavedToDisk, let tempURL = activeScreenshot?.tempFileURL {
            try? fileManager.removeItem(at: tempURL)
        }
        if isSavedToDisk, let targetURL = activeScreenshot?.targetDestinationURL, fileManager.fileExists(atPath: targetURL.path) {
            try? fileManager.removeItem(at: targetURL)
        }
        dismiss()
    }
    
    func dismiss() {
        let dismissedID = activeScreenshot?.id
        onScreenshotDismissed?()
        
        saveToDiskIfNeeded()
        
        if !isSavedToDisk && (isDropped || isCopied) {
            if let tempURL = activeScreenshot?.tempFileURL {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                    try? self?.fileManager.removeItem(at: tempURL)
                }
            }
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            guard self?.activeScreenshot?.id == dismissedID else { return }
            self?.activeScreenshot = nil
        }
    }
    
    func saveToDiskIfNeeded() {
        guard !isSavedToDisk, !isDeleted, !isDropped, !isCopied else { return }
        guard let screenshot = activeScreenshot else { return }
        
        let targetDir = monitorService.userTargetDirectoryURL
        let targetURL = screenshot.targetDestinationURL ?? targetDir.appendingPathComponent("Screenshot_\(Int(Date().timeIntervalSince1970)).png")
        
        var finalTargetURL = uniqueURL(for: targetURL)
        do {
            try fileManager.createDirectory(at: targetDir, withIntermediateDirectories: true)
            if let tempURL = screenshot.tempFileURL, fileManager.fileExists(atPath: tempURL.path) {
                try fileManager.moveItem(at: tempURL, to: finalTargetURL)
            } else {
                finalTargetURL = uniqueURL(for: targetURL.deletingPathExtension().appendingPathExtension("png"))
                guard writePNG(image: screenshot.image, to: finalTargetURL) else { return }
            }
        } catch {
            return
        }

        monitorService.markPathAsKnown(finalTargetURL.path)
        isSavedToDisk = true
        activeScreenshot?.targetDestinationURL = finalTargetURL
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
    
    private func writePNG(image: NSImage, to url: URL) -> Bool {
        guard let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let pngData = bitmap.representation(using: .png, properties: [:]) else { return false }
        return (try? pngData.write(to: url, options: .withoutOverwriting)) != nil
    }
    
    private func setupMonitoring() {
        monitorService.onScreenshotCaptured = { [weak self] image, previewImage, fileURL, fileName in
            self?.processNewScreenshot(image: image, previewImage: previewImage, fileURL: fileURL, fileName: fileName)
        }
    }
}
