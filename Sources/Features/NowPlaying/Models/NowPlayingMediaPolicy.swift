import Foundation

enum NowPlayingMediaPolicy {
    private static let browserIdentifiers = [
        "com.apple.safari", "com.google.chrome", "com.google.chrome.canary",
        "org.mozilla.firefox", "company.thebrowser.browser", "com.yandex.browser",
        "ru.yandex.yandexbrowser", "ru.yandex.desktop.yandex-browser",
        "com.microsoft.edgemac", "com.brave.browser", "org.chromium.chromium",
        "com.vivaldi.vivaldi", "com.operasoftware.opera"
    ]

    private static func contentHost(_ snapshot: NowPlayingSnapshot) -> String? {
        guard let value = snapshot.contentItemIdentifier?.trimmed, !value.isEmpty else { return nil }
        return URLComponents(string: value.contains("://") ? value : "https://" + value)?.host?.lowercased()
    }

    static func isYandexMusic(_ snapshot: NowPlayingSnapshot) -> Bool {
        let identifiers = [
            snapshot.playbackSource?.bundleIdentifier,
            snapshot.playbackSource?.parentBundleIdentifier
        ].compactMap { $0?.lowercased() }
        if identifiers.contains(where: { $0.contains("yandex.music") || $0.contains("yandex.desktop.music") || $0.contains("music.yandex") }) {
            return true
        }
        guard let host = contentHost(snapshot) else { return false }
        return host.hasPrefix("music.yandex.") || host.contains(".music.yandex.")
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
        guard isBrowser || identifiers.isEmpty else { return true }
        let knownVideoHosts = ["youtube.com", "youtu.be", "vimeo.com", "twitch.tv", "netflix.com"]
        if let host = contentHost(snapshot), knownVideoHosts.contains(where: { host == $0 || host.hasSuffix("." + $0) }) {
            return false
        }

        if isYandexMusic(snapshot) { return true }
        if isBrowser && snapshot.duration > 3_600 { return false }

        let isAudio = mediaType.contains("audio") || mediaType.contains("music")
        return isAudio && !snapshot.title.trimmed.isEmpty
            && !snapshot.artist.trimmed.isEmpty && (!isBrowser || !snapshot.album.trimmed.isEmpty)
    }
}
