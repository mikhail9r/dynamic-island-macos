internal import AppKit
import SwiftUI

nonisolated enum NowPlayingSourceFilter: RawRepresentable, Hashable, Sendable {
    case any
    case specific(bundleIdentifier: String)

    var rawValue: String {
        switch self {
        case .any:
            return "any"
        case .specific(let bundleIdentifier):
            return bundleIdentifier
        }
    }

    init?(rawValue: String) {
        let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        switch trimmed {
        case "any":
            self = .any
        case "appleMusic":
            self = .specific(bundleIdentifier: "com.apple.Music")
        case "spotify":
            self = .specific(bundleIdentifier: "com.spotify.client")
        case "youtubeMusic":
            self = .specific(bundleIdentifier: "com.github.th-ch.youtube-music")
        case "yandexMusic":
            self = .specific(bundleIdentifier: "ru.yandex.desktop.music")
        default:
            self = .specific(bundleIdentifier: trimmed)
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .any:
            return "settings.nowPlaying.sourceFilter.all"
        case .specific(let bundleIdentifier):
            return LocalizedStringKey(bundleIdentifier == "ru.yandex.desktop.music"
                ? "Яндекс Музыка" : Self.displayName(for: bundleIdentifier))
        }
    }

    @MainActor
    func allows(_ snapshot: NowPlayingSnapshot) -> Bool {
        switch self {
        case .any:
            return true
        case .specific(let bundleIdentifier):
            if bundleIdentifier == "ru.yandex.desktop.music" {
                return NowPlayingMediaPolicy.isYandexMusic(snapshot)
            }
            return sourceBundleIdentifiers(from: snapshot.playbackSource).contains(bundleIdentifier)
        }
    }

    static func resolved(_ rawValue: String?) -> Self {
        rawValue.flatMap(Self.init(rawValue:)) ?? .any
    }

    private static func displayName(for bundleIdentifier: String) -> String {
        if let runningApp = NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier).first,
           let localizedName = runningApp.localizedName?.trimmingCharacters(in: .whitespacesAndNewlines),
           !localizedName.isEmpty {
            return localizedName
        }

        if let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) {
            let fileDisplayName = FileManager.default.displayName(atPath: appURL.path)
            if !fileDisplayName.isEmpty {
                return fileDisplayName
            }
            return appURL.deletingPathExtension().lastPathComponent
        }

        return bundleIdentifier
    }

    private func sourceBundleIdentifiers(from source: NowPlayingPlaybackSource?) -> [String] {
        [
            source?.parentBundleIdentifier?.trimmingCharacters(in: .whitespacesAndNewlines),
            source?.bundleIdentifier?.trimmingCharacters(in: .whitespacesAndNewlines)
        ]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
    }
}
