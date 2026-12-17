import Foundation
import Combine
internal import AppKit

enum FileTrayPasteboard {
    static let localDragTypeIdentifier = "com.dynamicnotch.file-tray.local-drag"
    static let localDragPasteboardType = NSPasteboard.PasteboardType(localDragTypeIdentifier)
}

final class FileTrayPasteboardWriter: NSObject, NSPasteboardWriting {
    private let url: URL

    init(url: URL) {
        self.url = url.standardizedFileURL
    }

    func writableTypes(for pasteboard: NSPasteboard) -> [NSPasteboard.PasteboardType] {
        [.fileURL, .URL, FileTrayPasteboard.localDragPasteboardType]
    }

    func pasteboardPropertyList(forType type: NSPasteboard.PasteboardType) -> Any? {
        switch type {
        case .fileURL, .URL:
            return url.absoluteString
        case FileTrayPasteboard.localDragPasteboardType:
            return Data([1])
        default:
            return nil
        }
    }
}

private enum FileTrayRemovalPolicy: String, Codable {
    case deleteCopy
    case trashMovedOriginal
}

struct FileTrayItem: Identifiable, Equatable {
    let id: UUID
    let url: URL
    let displayName: String
    let isDirectory: Bool
    fileprivate let removalPolicy: FileTrayRemovalPolicy

    fileprivate init(
        url: URL,
        id: UUID = UUID(),
        removalPolicy: FileTrayRemovalPolicy = .deleteCopy
    ) {
        let standardizedURL = url.standardizedFileURL
        var isDirectoryValue: ObjCBool = false

        FileManager.default.fileExists(
            atPath: standardizedURL.path,
            isDirectory: &isDirectoryValue
        )

        self.id = id
        self.url = standardizedURL
        self.displayName = standardizedURL.lastPathComponent.isEmpty ?
        standardizedURL.deletingLastPathComponent().lastPathComponent :
        standardizedURL.lastPathComponent
        self.isDirectory = isDirectoryValue.boolValue
        self.removalPolicy = removalPolicy
    }

    var icon: NSImage {
        NSWorkspace.shared.icon(forFile: url.path)
    }

    var itemProvider: NSItemProvider {
        let provider = NSItemProvider(object: url as NSURL)
        provider.suggestedName = displayName
        provider.registerDataRepresentation(
            forTypeIdentifier: FileTrayPasteboard.localDragTypeIdentifier,
            visibility: .ownProcess
        ) { completion in
            completion(Data([1]), nil)
            return nil
        }
        return provider
    }

    var movesOutOfTrayOnDrag: Bool {
        removalPolicy == .trashMovedOriginal
    }
}

private struct FileTrayStoredItem: Codable {
    let id: UUID
    let path: String
    let removalPolicy: FileTrayRemovalPolicy

    init(id: UUID, path: String, removalPolicy: FileTrayRemovalPolicy) {
        self.id = id
        self.path = path
        self.removalPolicy = removalPolicy
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        id = try container.decode(UUID.self, forKey: .id)
        path = try container.decode(String.self, forKey: .path)
        removalPolicy = try container.decodeIfPresent(
            FileTrayRemovalPolicy.self,
            forKey: .removalPolicy
        ) ?? .trashMovedOriginal
    }
}

@MainActor
final class FileTrayViewModel: ObservableObject {
    @Published private(set) var isImporting = false
    private var pendingImports = 0
    var onShare: (([URL]) -> Void)?
    @Published var selectedItemIDs: Set<FileTrayItem.ID> = []
    @Published private(set) var items: [FileTrayItem] = []

    private static let persistedItemsKey = "settings.live.tray.persistedItems"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        restorePersistedItems()
    }

    var onItemsChange: (([FileTrayItem]) -> Void)? {
        didSet {
            onItemsChange?(items)
        }
    }

    var count: Int {
        items.count
    }

    var selectedCount: Int {
        selectedItems.count
    }

    var hasSelection: Bool {
        selectedItemIDs.isEmpty == false
    }

    var selectedItems: [FileTrayItem] {
        items.filter { selectedItemIDs.contains($0.id) }
    }

    func add(_ urls: [URL]) {
        add(urls, removalPolicy: .deleteCopy)
    }

    private func add(_ urls: [URL], removalPolicy: FileTrayRemovalPolicy) {
        var knownIdentities = Set(items.map { Self.identity(for: $0.url) })
        let newItems = urls.compactMap { url -> FileTrayItem? in
            let standardizedURL = url.standardizedFileURL
            guard standardizedURL.isFileURL else { return nil }

            let identity = Self.identity(for: standardizedURL)
            guard knownIdentities.insert(identity).inserted else { return nil }

            return FileTrayItem(url: standardizedURL, removalPolicy: removalPolicy)
        }

        guard !newItems.isEmpty else { return }

        updateItems(items + newItems)
    }

    func add(_ urls: [URL], mode: FileTrayUsageMode) async throws {
        guard !urls.isEmpty else { return }
        pendingImports += 1
        if pendingImports == 1 { isImporting = true }
        defer {
            pendingImports -= 1
            if pendingImports == 0 { isImporting = false }
        }
        let move = mode == .moveOriginals
        let results = try await FileTrayStorage.importItems(from: urls, moveOriginals: move)
        add(results.compactMap { try? $0.get() }, removalPolicy: move ? .trashMovedOriginal : .deleteCopy)
        for case .failure(let error) in results { throw error }
    }

    func shareSelection() {
        let selection = items.count == 1 ? items : selectedItems
        guard !selection.isEmpty else { return }
        onShare?(selection.map(\.url))
    }

    func toggleSelection(for item: FileTrayItem) {
        if selectedItemIDs.contains(item.id) {
            selectedItemIDs.remove(item.id)
        } else {
            selectedItemIDs.insert(item.id)
        }
    }

    func selectAll() {
        selectedItemIDs = Set(items.map { $0.id })
    }

    func clearSelection() {
        selectedItemIDs.removeAll()
    }

    func itemsForDrag(startingAt item: FileTrayItem) -> [FileTrayItem] {
        if selectedItemIDs.contains(item.id) {
            return selectedItems
        }

        return [item]
    }

    func remove(_ item: FileTrayItem) {
        updateItems(items.filter { $0.id != item.id })
        removeStoredFiles(for: [item])
    }

    func removeSelectedItems() {
        guard hasSelection else { return }

        let removedItems = items.filter { selectedItemIDs.contains($0.id) }
        let remainingItems = items.filter { selectedItemIDs.contains($0.id) == false }

        updateItems(remainingItems)
        removeStoredFiles(for: removedItems)
    }

    func clear() {
        let removedItems = items

        updateItems([])
        removeStoredFiles(for: removedItems)
    }

    func forgetMovedOutItems(_ movedItems: [FileTrayItem]) {
        let movedItemIDs = Set(
            movedItems
                .filter(\.movesOutOfTrayOnDrag)
                .map(\.id)
        )

        guard movedItemIDs.isEmpty == false else {
            return
        }

        updateItems(items.filter { movedItemIDs.contains($0.id) == false })
    }

    private func updateItems(_ newItems: [FileTrayItem]) {
        items = newItems
        selectedItemIDs.formIntersection(Set(newItems.map(\.id)))
        persistItems()
        onItemsChange?(newItems)
    }

    private static func identity(for url: URL) -> String {
        url.resolvingSymlinksInPath().standardizedFileURL.path
    }

    private func removeStoredFiles(for removedItems: [FileTrayItem]) {
        for item in removedItems {
            switch item.removalPolicy {
            case .deleteCopy:
                FileTrayStorage.deleteIfStoredInTray(item.url)

            case .trashMovedOriginal:
                FileTrayStorage.trashIfStoredInTray(item.url)
            }
        }
    }

    private func persistItems() {
        let storedItems = items.map {
            FileTrayStoredItem(
                id: $0.id,
                path: $0.url.path,
                removalPolicy: $0.removalPolicy
            )
        }

        do {
            let data = try JSONEncoder().encode(storedItems)
            defaults.set(data, forKey: Self.persistedItemsKey)
        } catch {
            defaults.removeObject(forKey: Self.persistedItemsKey)
        }
    }

    private func restorePersistedItems() {
        guard let data = defaults.data(forKey: Self.persistedItemsKey) else {
            return
        }

        do {
            let storedItems = try JSONDecoder().decode([FileTrayStoredItem].self, from: data)

            let restoredItems = storedItems.compactMap { storedItem -> FileTrayItem? in
                let url = URL(fileURLWithPath: storedItem.path).standardizedFileURL

                guard FileManager.default.fileExists(atPath: url.path) else {
                    return nil
                }

                return FileTrayItem(
                    url: url,
                    id: storedItem.id,
                    removalPolicy: storedItem.removalPolicy
                )
            }

            items = restoredItems
            selectedItemIDs = []

            if restoredItems.count != storedItems.count {
                persistItems()
            }
        } catch {
            defaults.removeObject(forKey: Self.persistedItemsKey)
        }
    }
}

nonisolated private enum FileTrayStorage {
    private static let importQueue = DispatchQueue(label: "dev.kett.dynamicisland.tray.import", qos: .userInitiated)

    static var rootURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Dynamic Island", isDirectory: true)
            .appendingPathComponent("FileTray", isDirectory: true)
    }

    static func deleteIfStoredInTray(_ url: URL) {
        guard let fileURL = storedFileURL(for: url) else {
            return
        }

        do {
            try FileManager.default.removeItem(at: fileURL)
        } catch {
            NSLog("Failed to delete File Tray copy: %@", error.localizedDescription)
        }
    }

    static func trashIfStoredInTray(_ url: URL) {
        guard let fileURL = storedFileURL(for: url) else {
            return
        }

        var trashedURL: NSURL?
        do {
            try FileManager.default.trashItem(at: fileURL, resultingItemURL: &trashedURL)
        } catch {
            NSLog("Failed to move File Tray item to Trash: %@", error.localizedDescription)
        }
    }

    private static func storedFileURL(for url: URL) -> URL? {
        let fileURL = url.standardizedFileURL.resolvingSymlinksInPath()
        let storageRootURL = rootURL.standardizedFileURL.resolvingSymlinksInPath()
        let storageRootPath = storageRootURL.path + "/"

        guard fileURL.path.hasPrefix(storageRootPath),
              FileManager.default.fileExists(atPath: fileURL.path) else {
            return nil
        }

        return fileURL
    }

    static func importItems(from urls: [URL], moveOriginals: Bool) async throws -> [Result<URL, Error>] {
        try await withCheckedThrowingContinuation { continuation in
            importQueue.async {
                let folder = rootURL
                let manager = FileManager.default
                do {
                    try manager.createDirectory(at: folder, withIntermediateDirectories: true)
                } catch {
                    continuation.resume(throwing: error)
                    return
                }
                let storage = folder.resolvingSymlinksInPath().standardizedFileURL.path
                let results = urls.map { url in
                    Result<URL, Error> {
                        let source = url.standardizedFileURL
                        let path = source.resolvingSymlinksInPath().path
                        guard source.isFileURL, path != "/", path != storage,
                              !storage.hasPrefix(path + "/"), !path.hasPrefix(storage + "/") else {
                            throw CocoaError(.fileWriteInvalidFileName)
                        }
                        let destination = uniqueDestinationURL(for: source, in: folder)
                        if moveOriginals {
                            try manager.moveItem(at: source, to: destination)
                        } else {
                            try manager.copyItem(at: source, to: destination)
                        }
                        return destination
                    }
                }
                continuation.resume(returning: results)
            }
        }
    }

    private static func uniqueDestinationURL(for sourceURL: URL, in folder: URL) -> URL {
        let preferredName = sourceURL.lastPathComponent
        let baseURL = folder.appendingPathComponent(preferredName, isDirectory: sourceURL.hasDirectoryPath)

        guard FileManager.default.fileExists(atPath: baseURL.path) else {
            return baseURL
        }

        let name = sourceURL.deletingPathExtension().lastPathComponent
        let ext = sourceURL.pathExtension

        for index in 1...999 {
            let fileName = ext.isEmpty ? "\(name) \(index)" : "\(name) \(index).\(ext)"
            let candidate = folder.appendingPathComponent(fileName, isDirectory: sourceURL.hasDirectoryPath)

            if FileManager.default.fileExists(atPath: candidate.path) == false {
                return candidate
            }
        }

        return folder.appendingPathComponent(UUID().uuidString, isDirectory: sourceURL.hasDirectoryPath)
    }
}
