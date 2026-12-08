import Foundation

enum NowPlayingMediaPolicy {
    private static let browserIdentifiers = [
        "com.apple.safari", "com.google.chrome", "com.google.chrome.canary",
        "org.mozilla.firefox", "company.thebrowser.browser", "com.yandex.browser",
        "ru.yandex.yandexbrowser", "com.microsoft.edgemac", "com.brave.browser"
    ]

    static func isYandexMusic(_ snapshot: NowPlayingSnapshot) -> Bool {
        let identifiers = [
            snapshot.playbackSource?.bundleIdentifier,
            snapshot.playbackSource?.parentBundleIdentifier,
            snapshot.contentItemIdentifier
        ].compactMap { $0?.lowercased() }.joined(separator: " ")
        return identifiers.contains("yandex.music") || identifiers.contains("yandex.desktop.music")
            || identifiers.contains("music.yandex")
            || identifiers.contains("music.yandex.ru")
    }

    static func allows(_ snapshot: NowPlayingSnapshot, browserVideoEnabled: Bool) -> Bool {
        guard !browserVideoEnabled else { return true }
        let mediaType = snapshot.mediaType?.lowercased() ?? ""
        if mediaType.contains("video") || mediaType.contains("movie") { return false }
        let identifiers = [
            snapshot.playbackSource?.bundleIdentifier,
            snapshot.playbackSource?.parentBundleIdentifier
        ].compactMap { $0?.lowercased() }
        let isBrowser = identifiers.contains { identifier in
            browserIdentifiers.contains { identifier == $0 || identifier.hasPrefix($0 + ".") }
        }
        guard isBrowser else {

            if identifiers.isEmpty {
                let isAudio = mediaType.contains("audio") || mediaType.contains("music")
                return isAudio && !snapshot.title.trimmed.isEmpty && !snapshot.artist.trimmed.isEmpty
            }
            return true
        }
        if snapshot.duration > 3_600 { return false }

        let contentIdentifier = snapshot.contentItemIdentifier?.lowercased() ?? ""
        let knownVideoHosts = ["youtube.com", "youtu.be", "vimeo.com", "twitch.tv", "netflix.com"]
        if knownVideoHosts.contains(where: contentIdentifier.contains) { return false }

        if isYandexMusic(snapshot) { return true }

        let isAudio = mediaType.contains("audio") || mediaType.contains("music")
        return isAudio && !snapshot.title.trimmed.isEmpty
            && !snapshot.artist.trimmed.isEmpty && !snapshot.album.trimmed.isEmpty
    }
}
