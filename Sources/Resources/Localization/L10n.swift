import Foundation

enum L10n {

    private static let cacheLock = NSLock()
    private static var cache: [String: [String: [String: String]]] = [:]

    static func logResolvedLanguage() {
        let raw = UserDefaults.standard.string(forKey: GeneralSettingsStorage.Keys.appLanguage)
        let lang = DynamicNotchLanguage.resolved(raw)
        let ru = table()["ru"]?.count ?? 0
        let tableEn = table()["en"]?.count ?? 0
        let sample = table()["ru"]?["menuBar.settings"] ?? "∅"
        let line = "[L10n] raw=\(raw ?? "nil") → \(lang.rawValue) | ru:\(ru) en:\(tableEn) | 'menuBar.settings'→'\(sample)' | bundle=\(Bundle.main.bundleIdentifier ?? "?") | resourceURL=\(Bundle.main.resourceURL?.path ?? "nil")\n"
        let url = URL(fileURLWithPath: "/tmp/di_l10n.txt")
        if let fh = FileHandle(forWritingAtPath: url.path) {
            fh.seekToEndOfFile()
            fh.write(Data(line.utf8))
            fh.closeFile()
        } else {
            try? line.write(to: url, atomically: true, encoding: .utf8)
        }
    }

    static func app(_ key: String, fallback: String? = nil) -> String {
        string(
            key,
            language: DynamicNotchLanguage.resolved(
                UserDefaults.standard.string(forKey: GeneralSettingsStorage.Keys.appLanguage)
            ),
            fallback: fallback
        )
    }

    static func notch(_ key: String, fallback: String? = nil) -> String {
        string(
            key,
            language: DynamicNotchLanguage.resolved(
                UserDefaults.standard.string(forKey: GeneralSettingsStorage.Keys.notchLanguage)
            ).effectiveNotchLanguage,
            fallback: fallback
        )
    }

    static func string(_ key: String, language: DynamicNotchLanguage, fallback: String? = nil) -> String {
        value(for: key, languages: language.chain, fallback: fallback)
    }

    static func string(_ key: String, locale: Locale, fallback: String? = nil) -> String {
        value(for: key, languages: locale.dynamicNotchLocalizationCandidates, fallback: fallback)
    }

    static func format(
        _ key: String,
        locale: Locale,
        fallback: String? = nil,
        _ arguments: CVarArg...
    ) -> String {
        let format = string(key, locale: locale, fallback: fallback)
        return String(format: format, locale: locale, arguments: arguments)
    }

    private static func value(for key: String, languages: [String], fallback: String?) -> String {
        let table = table()

        for candidate in languages + ["en", "ru"] {
            if let v = table[candidate]?[key], !v.isEmpty { return v }
        }
        return fallback ?? key
    }

    private static func table() -> [String: [String: String]] {
        cacheLock.lock()
        defer { cacheLock.unlock() }
        if let cached = cache["main"] { return cached }

        var result: [String: [String: String]] = [:]

        let candidates: [URL?] = [
            Bundle.main.resourceURL?.appendingPathComponent("strings.json"),
            Bundle.main.bundleURL.appendingPathComponent("Contents/Resources/strings.json"),
            URL(fileURLWithPath: "Sources/Resources/Localization/Localizable.xcstrings"),
            URL(fileURLWithPath: "strings.json"),
        ]

        for url in candidates.compactMap({ $0 }) where FileManager.default.fileExists(atPath: url.path) {
            if let data = try? Data(contentsOf: url),
               let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let strings = dict["strings"] as? [String: Any] {
                for (key, raw) in strings {
                    guard let entry = raw as? [String: Any],
                          let localizations = entry["localizations"] as? [String: Any] else { continue }
                    for (lang, loc) in localizations {
                        guard let locDict = loc as? [String: Any],
                              let unit = locDict["stringUnit"] as? [String: Any],
                              let value = unit["value"] as? String else { continue }
                        var inner = result[lang] ?? [:]
                        inner[key] = value
                        result[lang] = inner
                    }
                }
                break
            }
        }

        cache["main"] = result
        return result
    }
}

extension Locale {
    var dynamicNotchLocalizationCandidates: [String] {
        let normalized = identifier.replacingOccurrences(of: "_", with: "-")
        let components = normalized.split(separator: "-").map(String.init)
        var candidates: [String] = []

        if !normalized.isEmpty {
            candidates.append(normalized)
        }

        if components.count >= 2 {
            candidates.append(components.prefix(2).joined(separator: "-"))
        }

        if let languageCode = components.first {
            candidates.append(languageCode)
        }

        var seen = Set<String>()
        return candidates.filter { seen.insert($0).inserted }
    }

    func dn(_ key: String, fallback: String? = nil) -> String {
        L10n.string(key, locale: self, fallback: fallback)
    }

    func dnFormat(_ key: String, fallback: String? = nil, _ arguments: CVarArg...) -> String {
        L10n.format(key, locale: self, fallback: fallback, arguments)
    }
}

private extension DynamicNotchLanguage {

    var chain: [String] {
        var codes: [String] = []
        if self != .system { codes.append(rawValue) }
        if let base = rawValue.split(separator: "-").first, base != rawValue {
            codes.append(String(base))
        }
        codes.append("en")
        return codes
    }
}
