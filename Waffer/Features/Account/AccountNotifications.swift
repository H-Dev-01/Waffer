//
//  AccountNotifications.swift
//  Waffer
//
//  The two notification settings added with the account (Notification Settings):
//  the weekly digest and points updates. Delivered locally until a push service
//  is connected.
//  Developer: Hussain Mohammed (202402183)
//

import SwiftUI
import UserNotifications

enum AccountNotifications {
    private static let digestID = "waffer.weeklyDigest"

    /// Thursday 7 pm, every week.
    static func scheduleWeeklyDigest(_ isOn: Bool) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [digestID])
        guard isOn else { return }
        Task {
            guard await isAllowed(center) else { return }
            let content = UNMutableNotificationContent()
            content.title = AppText.string("This week on Waffer")
            content.body = AppText.string("Fresh offers from home businesses near you. Take a look before the weekend.")
            content.sound = .default
            var date = DateComponents()
            date.weekday = 5          // Thursday
            date.hour = 19
            let request = UNNotificationRequest(identifier: digestID, content: content,
                                                trigger: UNCalendarNotificationTrigger(dateMatching: date, repeats: true))
            try? await center.add(request)
        }
    }

    /// "You earned 120 points" after a pickup is handed over (F04 / F09).
    static func notifyPointsEarned(_ points: Int, reason: String) {
        guard points > 0, ReminderSetting.pointsUpdates.isOn else { return }
        let center = UNUserNotificationCenter.current()
        Task {
            guard await isAllowed(center) else { return }
            let content = UNMutableNotificationContent()
            content.title = AppText.string("You earned \(points) points")
            content.body = AppText.string("\(reason). Spend them on vouchers in Rewards.")
            content.sound = .default
            let request = UNNotificationRequest(identifier: "waffer.points.\(UUID().uuidString)", content: content,
                                                trigger: UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false))
            try? await center.add(request)
        }
    }

    private static func isAllowed(_ center: UNUserNotificationCenter) async -> Bool {
        let status = await center.notificationSettings().authorizationStatus
        return status == .authorized || status == .provisional
    }
}

// MARK: - App preferences (Profile · Appearance, Language, Privacy)

enum AppAppearance: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: Self { self }
    static let storageKey = "app.appearance"

    var title: String {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    var detail: String {
        switch self {
        case .system: "Match your iPhone's setting"
        case .light: "Always light"
        case .dark: "Always dark"
        }
    }

    var symbol: String {
        switch self {
        case .system: "circle.lefthalf.filled"
        case .light: "sun.max"
        case .dark: "moon"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

/// Waffer's display language (Profile · Language, Welcome). Arabic also flips the layout to right-to-left.
enum AppLanguage: String, CaseIterable, Identifiable {
    case english = "en"
    case arabic = "ar"

    var id: Self { self }
    static let storageKey = "app.language"

    var nativeName: String { self == .english ? "English" : "العربية" }
    var englishName: String { self == .english ? "English" : "Arabic" }
    /// Arabic keeps Western digits (2,450, 20%), as in the Figma AR frames.
    var locale: Locale { Locale(identifier: self == .arabic ? "ar@numbers=latn" : rawValue) }
    var layoutDirection: LayoutDirection { self == .arabic ? .rightToLeft : .leftToRight }
}

enum PrivacySetting: String, CaseIterable, Identifiable {
    case preciseLocation = "privacy.preciseLocation"
    case personalisedOffers = "privacy.personalisedOffers"
    case usageAnalytics = "privacy.usageAnalytics"

    var id: Self { self }

    var title: String {
        switch self {
        case .preciseLocation: "Use precise location"
        case .personalisedOffers: "Personalised offers"
        case .usageAnalytics: "Share usage analytics"
        }
    }

    var detail: String {
        switch self {
        case .preciseLocation: "Measure distances from where you are. When off, Waffer uses your chosen area."
        case .personalisedOffers: "Show offers from the categories you picked first on Home."
        case .usageAnalytics: "Help us improve Waffer with anonymous usage data. Never shared with sellers."
        }
    }

    var symbol: String {
        switch self {
        case .preciseLocation: "location"
        case .personalisedOffers: "sparkles"
        case .usageAnalytics: "chart.bar"
        }
    }

    var defaultValue: Bool {
        switch self {
        case .preciseLocation, .personalisedOffers: true
        case .usageAnalytics: false
        }
    }

    var isOn: Bool {
        UserDefaults.standard.object(forKey: rawValue) as? Bool ?? defaultValue
    }
}
