//
//  ExpiryReminders.swift
//  Waffer
//
//  F08 – Expiry reminders (screen 8.3)
//  Developer: Husain Jaafar (202303186)
//
//  Stores the notification switches and schedules a local notification
//  1 day before each saved offer ends ("Saved home businesses").
//  The "Voucher expiry" switch is read by F04 (wallet vouchers – Abbas Naser),
//  which knows each voucher's end date: check `ReminderSetting.voucherExpiry.isOn`.
//  The "Points updates" switch is read by the account notifications (Hussain Mohammed):
//  check `ReminderSetting.pointsUpdates.isOn` before telling the customer about points.
//

import Foundation
import UserNotifications

enum ReminderSetting: String, CaseIterable, Identifiable {
    case newOffersNearby = "settings.notify.newOffersNearby"
    case savedBusinesses = "settings.notify.savedBusinesses"
    case voucherExpiry = "settings.notify.voucherExpiry"
    case pointsUpdates = "settings.notify.pointsUpdates"
    case followedReels = "settings.notify.followedReels"

    var id: Self { self }

    var title: String {
        switch self {
        case .newOffersNearby: "New offers nearby"
        case .savedBusinesses: "Saved home businesses"
        case .voucherExpiry: "Voucher expiry reminders"
        case .pointsUpdates: "Points updates"
        case .followedReels: "Reels from followed businesses"
        }
    }

    var detail: String {
        switch self {
        case .newOffersNearby: "When a home business near you posts an offer."
        case .savedBusinesses: "Offers from your favourites, and a reminder 1 day before a saved offer ends."
        case .voucherExpiry: "A reminder 3 days before a voucher in your wallet ends."
        case .pointsUpdates: "When you earn points for a collected order."
        case .followedReels: "When a business you follow posts a new reel."
        }
    }

    var symbol: String {
        switch self {
        case .newOffersNearby: "location"
        case .savedBusinesses: "heart"
        case .voucherExpiry: "ticket"
        case .pointsUpdates: "star.circle"
        case .followedReels: "play.rectangle"
        }
    }

    /// Defaults: the two F08 reminders are on, the rest off (onboarding can turn them on).
    var defaultValue: Bool {
        switch self {
        case .savedBusinesses, .voucherExpiry: true
        case .newOffersNearby, .followedReels, .pointsUpdates: false
        }
    }

    var isOn: Bool {
        UserDefaults.standard.object(forKey: rawValue) as? Bool ?? defaultValue
    }
}

enum ExpiryReminderScheduler {
    static let savedOfferLead: TimeInterval = 24 * 60 * 60        // 1 day
    static let voucherLead: TimeInterval = 3 * 24 * 60 * 60       // 3 days
    private static let prefix = "waffer.expiry."

    /// Asks for notification permission the first time a reminder switch is used.
    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    /// Replaces all expiry reminders with ones for the current saved offers.
    static func reschedule(savedOffers: [SavedOffer], now: Date = .now) {
        let center = UNUserNotificationCenter.current()
        Task {
            let pending = await center.pendingNotificationRequests()
                .map(\.identifier)
                .filter { $0.hasPrefix(prefix) }
            center.removePendingNotificationRequests(withIdentifiers: pending)

            guard ReminderSetting.savedBusinesses.isOn else { return }
            let settings = await center.notificationSettings()
            guard settings.authorizationStatus == .authorized
                    || settings.authorizationStatus == .provisional else { return }

            for saved in savedOffers {
                let fireDate = saved.offer.endsAt.addingTimeInterval(-savedOfferLead)
                guard fireDate > now else { continue }

                let content = UNMutableNotificationContent()
                content.title = "Ends tomorrow: \(saved.offer.title)"
                content.body = "Your saved offer from \(saved.offer.business.name) ends in 24 hours."
                content.sound = .default

                let components = Calendar.current.dateComponents(
                    [.year, .month, .day, .hour, .minute], from: fireDate)
                let request = UNNotificationRequest(
                    identifier: prefix + saved.offer.id.uuidString,
                    content: content,
                    trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false))
                try? await center.add(request)
            }
        }
    }
}
