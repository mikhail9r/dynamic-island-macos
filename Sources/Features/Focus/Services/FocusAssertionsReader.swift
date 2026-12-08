import Foundation

enum FocusAssertionState: Equatable {
    case unreadable
    case off
    case on(identifier: String)
}

nonisolated final class FocusAssertionsReader: Sendable {
    static let shared = FocusAssertionsReader()

    private let path = FileManager.default
        .homeDirectoryForCurrentUser
        .appendingPathComponent("Library/DoNotDisturb/DB/Assertions.json")

    private init() {}

    var fileURL: URL { path }

    private struct AssertionsRoot: Decodable {
        let data: [Entry]
    }

    private struct Entry: Decodable {
        let storeAssertionRecords: [Record]?
    }

    private struct Record: Decodable {
        let assertionDetails: Details?
    }

    private struct Details: Decodable {
        let assertionDetailsModeIdentifier: String?
    }

    func readState() -> FocusAssertionState {
        guard let data = try? Data(contentsOf: path) else {

            return .unreadable
        }

        guard let root = try? JSONDecoder().decode(AssertionsRoot.self, from: data) else {

            return .off
        }

        for entry in root.data {
            for record in entry.storeAssertionRecords ?? [] {
                if let identifier = record.assertionDetails?.assertionDetailsModeIdentifier,
                   !identifier.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    return .on(identifier: identifier)
                }
            }
        }

        return .off
    }
}
