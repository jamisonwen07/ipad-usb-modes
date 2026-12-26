import AppKit
import Combine

enum AppLanguage: String, CaseIterable {
    case system, traditional = "zh-Hant", simplified = "zh-Hans", english = "en", japanese = "ja", korean = "ko"
    case spanish = "es", russian = "ru", french = "fr"

    /// Always show each language in its own script so the user can switch back.
    @MainActor var title: String {
        switch self {
        case .system: return L("language.system")
        case .traditional: return "繁體中文"
        case .simplified: return "简体中文"
        case .english: return "English"
        case .japanese: return "日本語"
        case .korean: return "한국어"
        case .spanish: return "Español"
        case .russian: return "Русский"
        case .french: return "Français"
        }
    }

    func resolved(for identifier: String?) -> Self {
        guard self == .system else { return self }
        let language = Locale.Language(identifier: identifier ?? "en")
        guard let code = language.languageCode?.identifier else { return .english }
        if code == "zh" {
            return language.script?.identifier == "Hant" ? .traditional : .simplified
        }
        guard let match = Self(rawValue: code), match != .system else { return .english }
        return match
    }
}

/// Shared by AppKit and SwiftUI. Never change AppleLanguages or restart the sender.
@MainActor
@objc(ODLanguage)
final class LanguageSettings: NSObject, ObservableObject {
    @objc static let shared = LanguageSettings(defaults: .standard)
    private let defaults: UserDefaults
    private static let key = "AppLanguage"
    @Published private(set) var selection: AppLanguage
    @Published private(set) var current: AppLanguage
    @objc var onChange: (() -> Void)?
    private var resources: Bundle?

    init(defaults: UserDefaults) {
        self.defaults = defaults
        let saved = AppLanguage(rawValue: defaults.string(forKey: Self.key) ?? "") ?? .system
        selection = saved
        let resolved = saved.resolved(for: Locale.preferredLanguages.first)
        current = resolved
        resources = Self.bundle(for: resolved)
        super.init()
        for event in [NSLocale.currentLocaleDidChangeNotification, NSApplication.didBecomeActiveNotification] {
            NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: event, object: nil)
        }
    }

    private static func bundle(for language: AppLanguage) -> Bundle? {
        guard let url = Bundle.main.resourceURL else { return nil }
        return Bundle(url: url.appendingPathComponent(language.rawValue + ".lproj"))
    }

    func choose(_ language: AppLanguage) {
        guard language != selection else { return }
        defaults.set(language.rawValue, forKey: Self.key)
        selection = language
        refresh()
    }

    @objc private func refresh() {
        let next = selection.resolved(for: Locale.preferredLanguages.first)
        guard current != next else { return }
        resources = Self.bundle(for: next)
        current = next
        onChange?()
    }

    @objc func text(_ key: String) -> String {
        guard !key.isEmpty else { return "" }
        return (resources ?? Bundle.main).localizedString(forKey: key, value: nil, table: nil)
    }
}

@MainActor
func L(_ key: String, _ arguments: String...) -> String {
    let format = LanguageSettings.shared.text(key)
    return arguments.isEmpty ? format : String(format: format, arguments: arguments)
}
