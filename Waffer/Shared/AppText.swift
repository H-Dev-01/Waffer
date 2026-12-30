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

enum AppText {
    static var language: AppLanguage {
        UserDefaults.standard.string(forKey: AppLanguage.storageKey).flatMap(AppLanguage.init(rawValue:)) ?? .english
    }

    static var isArabic: Bool { language == .arabic }

    /// Looks "…" up in Localizable.xcstrings: `AppText.string("Only \(left) left")`.
    static func string(_ text: String.LocalizationValue) -> String {
        String(localized: LocalizedStringResource(text, locale: language.locale))
    }

    /// The Arabic of a fixed name kept in a `String`, such as a category or an area.
    static func translated(_ name: String) -> String {
        string(String.LocalizationValue(name))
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
