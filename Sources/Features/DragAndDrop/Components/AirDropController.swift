import SwiftUI
internal import AppKit
import Combine

@MainActor
final class NotchAirDropController: NSObject, ObservableObject {
    @Published var isTargeted = false {
        didSet {
            guard oldValue != isTargeted else { return }

            airDropViewModel.setDraggingFile(isTargeted)
        }
    }

    private let airDropViewModel: AirDropNotchViewModel
    private let fileTrayViewModel: FileTrayViewModel
    private var sharingService: NSSharingService?
    private var transferID: UUID?

    init(
        airDropViewModel: AirDropNotchViewModel,
        fileTrayViewModel: FileTrayViewModel
    ) {
        self.airDropViewModel = airDropViewModel
        self.fileTrayViewModel = fileTrayViewModel
        super.init()
        fileTrayViewModel.onShare = { [weak self] urls in
            self?.beginShare(with: urls)
        }
    }

    func resetTargetState() {
        if isTargeted { isTargeted = false }
        airDropViewModel.setDraggingFile(false)
    }

    private func finishDrop() {
        airDropViewModel.handleSuccessfulDrop()
        if isTargeted { isTargeted = false }
    }

    func handlePasteboardDrop(_ pasteboard: NSPasteboard) -> Bool {
        guard let urls = pasteboard.fileURLsForAirDrop(), !urls.isEmpty else { return false }
        finishDrop()
        DispatchQueue.main.async { [weak self] in
            self?.beginShare(with: urls)
        }
        return true
    }

    func handleTrayDrop(_ pasteboard: NSPasteboard, mode: FileTrayUsageMode) -> Bool {
        guard let urls = pasteboard.fileURLsForAirDrop(), !urls.isEmpty else { return false }
        finishDrop()
        Task {
            do {
                try await fileTrayViewModel.add(urls, mode: mode)
            } catch {
                present(error: error)
            }
        }
        return true
    }

    private func beginShare(with urls: [URL]) {
        guard !urls.isEmpty else { return }
        guard sharingService == nil else {
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        guard let service = NSSharingService(named: .sendViaAirDrop),
              service.canPerform(withItems: urls) else {
            let error = NSError(
                domain: "DynamicIsland.AirDrop", code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Не удалось открыть AirDrop. Проверьте доступность файлов, Wi-Fi и Bluetooth."]
            )
            present(error: error)
            return
        }

        let id = UUID()
        transferID = id
        sharingService = service
        service.delegate = self
        airDropViewModel.beginTransfer(id: id, urls: urls)
        NSApp.activate(ignoringOtherApps: true)
        service.perform(withItems: urls)
    }

    private func present(error: Error) {
        NSApp.activate(ignoringOtherApps: true)
        NSAlert(error: error).runModal()
    }
}

extension NotchAirDropController: NSSharingServiceDelegate {
    func sharingService(_ service: NSSharingService, didShareItems items: [Any]) {
        guard let id = finishShare(service) else { return }
        airDropViewModel.completeTransfer(id: id)
    }

    func sharingService(_ service: NSSharingService, didFailToShareItems items: [Any], error: Error) {
        guard let id = finishShare(service) else { return }
        if (error as NSError).code == NSUserCancelledError {
            airDropViewModel.clearTransfer()
        } else {
            airDropViewModel.failTransfer(id: id, error: error)
            present(error: error)
        }
    }

    private func finishShare(_ service: NSSharingService) -> UUID? {
        guard service === sharingService, let id = transferID else { return nil }
        service.delegate = nil
        sharingService = nil
        transferID = nil
        return id
    }
}

extension NSPasteboard {
    var isFileTrayLocalDrag: Bool {
        availableType(from: [FileTrayPasteboard.localDragPasteboardType]) != nil ||
        pasteboardItems?.contains {
            $0.data(forType: FileTrayPasteboard.localDragPasteboardType) != nil
        } == true
    }

    var containsAirDropFiles: Bool {
        fileURLsForAirDrop()?.isEmpty == false
    }

    func fileURLsForAirDrop() -> [URL]? {
        let readOptions: [NSPasteboard.ReadingOptionKey: Any] = [
            .urlReadingFileURLsOnly: true
        ]

        if let urls = readObjects(forClasses: [NSURL.self], options: readOptions) as? [URL],
           !urls.isEmpty {
            return urls.filter(\.isFileURL)
        }

        let pasteboardItemURLs = pasteboardItems?.compactMap { item in
            if let string = item.string(forType: .fileURL),
               let url = URL(string: string),
               url.isFileURL {
                return url
            }

            if let string = item.string(forType: .URL),
               let url = URL(string: string),
               url.isFileURL {
                return url
            }

            return nil
        }

        if let pasteboardItemURLs, !pasteboardItemURLs.isEmpty {
            return pasteboardItemURLs
        }

        return nil
    }
}
