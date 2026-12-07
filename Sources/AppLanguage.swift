import Foundation

enum AppLanguage: String {
    case ru, en

    static func preferred(defaults: UserDefaults = .standard, languages: [String] = Locale.preferredLanguages) -> Self {
        if let saved = defaults.string(forKey: "interfaceLanguage"), let language = Self(rawValue: saved) {
            return language
        }
        let preferred = Bundle.preferredLocalizations(from: ["en", "ru"], forPreferences: languages)
        return preferred.first == "ru" ? .ru : .en
    }

    func save(to defaults: UserDefaults = .standard) {
        defaults.set(rawValue, forKey: "interfaceLanguage")
    }

    func text(_ english: String, _ russian: String) -> String { self == .ru ? russian : english }
    var name: String { text("Pixel Grandpa", "Пиксельный дед") }
}
