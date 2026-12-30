//
//  ExpiryReminders.swift
//  Waffer
//
//  F08 – Expiry reminders (screen 8.3)
//  Developer: Husain Jaafar (202303186)
//
//  Stores the notification switches and schedules a local notification
//  1 day before each saved offer ends ("Saved home businesses"), plus the
//  "Weekly digest" every Sunday morning (Figma: Notification settings).
//  Permission is asked the first time an offer is saved with a reminder on,
//  or when a switch is turned on (F08 test on #52).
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
    case weeklyDigest = "settings.notify.weeklyDigest"
    case voucherExpiry = "settings.notify.voucherExpiry"
    case pointsUpdates = "settings.notify.pointsUpdates"
    case followedReels = "settings.notify.followedReels"

    var id: Self { self }

    var title: String {
        switch self {
        case .newOffersNearby: "New offers nearby"
        case .savedBusinesses: "Saved home businesses"
        case .weeklyDigest: "Weekly digest"
        case .voucherExpiry: "Voucher expiry reminders"
        case .pointsUpdates: "Points updates"
        case .followedReels: "Reels from followed businesses"
        }
    }

    var detail: String {
        switch self {
        case .newOffersNearby: "When a home business near you posts an offer."
        case .savedBusinesses: "Offers from your favourites, and a reminder 1 day before a saved offer ends."
        case .weeklyDigest: "Top offers every Sunday morning."
        case .voucherExpiry: "A reminder 3 days before a voucher in your wallet ends."
        case .pointsUpdates: "When you earn points for a collected order."
        case .followedReels: "When a business you follow posts a new reel."
        }
    }

    var symbol: String {
        switch self {
        case .newOffersNearby: "location"
        case .savedBusinesses: "heart"
        case .weeklyDigest: "calendar"
        case .voucherExpiry: "ticket"
        case .pointsUpdates: "star.circle"
        case .followedReels: "play.rectangle"
        }
    }

    /// Defaults: the two F08 reminders are on, the rest off (onboarding can turn them on).
    var defaultValue: Bool {
        switch self {
        case .savedBusinesses, .voucherExpiry: true
        case .newOffersNearby, .followedReels, .pointsUpdates, .weeklyDigest: false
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
    private static let digestID = "waffer.digest.weekly"

    /// Asks for notification permission. Returns whether notifications are allowed.
    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    /// The current notification permission, for the banner on Notification Settings.
    static func permissionStatus() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    /// Asks only if the customer hasn't been asked yet. Returns true when permission
    /// was just given, so the caller can schedule the reminders that were skipped.
    static func requestPermissionIfNeeded() async -> Bool {
        guard await permissionStatus() == .notDetermined else { return false }
        return await requestPermission()
    }

    private static func isAllowed(_ status: UNAuthorizationStatus) -> Bool {
        status == .authorized || status == .provisional
    }

    /// Replaces all expiry reminders with ones for the current saved offers, and
    /// keeps the weekly digest in step with its switch. Called at launch, whenever the
    /// saved list changes, and when a switch changes.
    static func reschedule(savedOffers: [SavedOffer], now: Date = .now) {
        let center = UNUserNotificationCenter.current()
        Task {
            let pending = await center.pendingNotificationRequests()
                .map(\.identifier)
                .filter { $0.hasPrefix(prefix) || $0 == digestID }
            center.removePendingNotificationRequests(withIdentifiers: pending)

            guard isAllowed(await center.notificationSettings().authorizationStatus) else { return }
            if ReminderSetting.weeklyDigest.isOn { await addWeeklyDigest(to: center) }
            guard ReminderSetting.savedBusinesses.isOn else { return }

            for saved in savedOffers {
                let fireDate = saved.offer.endsAt.addingTimeInterval(-savedOfferLead)
                guard fireDate > now else { continue }

                let content = UNMutableNotificationContent()
                content.title = AppText.string("Ends tomorrow: \(saved.offer.title)")
                content.body = AppText.string("Your saved offer from \(saved.offer.business.name) ends in 24 hours.")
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

    /// "Weekly digest": every Sunday at 9 AM (Figma: "Top offers every Sunday morning").
    private static func addWeeklyDigest(to center: UNUserNotificationCenter) async {
        let content = UNMutableNotificationContent()
        content.title = AppText.string("This week on Waffer")
        content.body = AppText.string("Top offers from home businesses near you, and saved offers that end soon.")
        content.sound = .default

        var sundayMorning = DateComponents()
        sundayMorning.weekday = 1   // Sunday
        sundayMorning.hour = 9
        let request = UNNotificationRequest(
            identifier: digestID,
            content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: sundayMorning, repeats: true))
        try? await center.add(request)
    }
}
