//
//  AppText.swift
//  Waffer
//
//  Text built in code (not written directly in a `Text`) in the language chosen in the app.
//  `Text("…")` finds its Arabic by itself, but a `String` made with "…" stays English and
//  `String(localized:)` alone follows the device's language, not the app's (RTL-1).
//  Used by F01 and F06 (Ali Khalifa).
//

import Foundation

/// `nonisolated`, so error messages and other non-main-actor text can use it too.
nonisolated enum AppText {
    /// The same key and value as `AppLanguage` (Account), which is main-actor.
    static var isArabic: Bool { UserDefaults.standard.string(forKey: "app.language") == "ar" }

    /// For dates and lists built in code. Arabic keeps Western digits. English follows the device,
    /// unless the device isn't in English: an Arabic one gave "٦:٣٠ م" in the English app.
    static var locale: Locale {
        if isArabic { return Locale(identifier: "ar@numbers=latn") }
        return Locale.current.language.languageCode == .english ? .current : Locale(identifier: "en_BH")
    }

    /// Looks "…" up in Localizable.xcstrings: `AppText.string("Only \(left) left")`.
    static func string(_ text: String.LocalizationValue) -> String {
        String(localized: LocalizedStringResource(text, locale: isArabic ? locale : Locale(identifier: "en")))
    }

    /// The Arabic of a fixed text kept in a `String`, such as a category, an area or a row's label.
    /// Text without a translation, such as a business's name, comes back as it is.
    static func translated(_ text: String) -> String {
        guard isArabic, let arabicBundle else { return text }
        return arabicBundle.localizedString(forKey: text, value: text, table: nil)
    }

    private static let arabicBundle = Bundle.main.path(forResource: "ar", ofType: "lproj").flatMap(Bundle.init(path:))

    /// "6:30 PM", or "6:30 م" in Arabic.
    static func time(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: locale))
    }

    /// A count with its noun in Arabic, which has its own words for one and two, a plural for
    /// 3 to 10 and a singular again from 11: ساعة، ساعتين، 5 ساعات، 11 ساعة.
    static func arabicCount(_ count: Int, one: String, two: String, few: String, many: String) -> String {
        switch count {
        case 1: one
        case 2: two
        default: (3...10).contains(count % 100) ? "\(count) \(few)" : "\(count) \(many)"
        }
    }
}
