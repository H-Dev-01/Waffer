//
//  VerificationMessenger.swift
//  Waffer
//
//  Delivers the 6-digit sign-up code. Until an SMS provider is connected to a
//  backend, the code arrives as a local notification ("Your Waffer code is …"),
//  as in the prototype's Verify screen.
//  Developer: Hussain Mohammed (202402183)
//

import Foundation
import UserNotifications

enum VerificationMessenger {
    static func deliver(code: String) {
        Task {
            let center = UNUserNotificationCenter.current()
            let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = AppText.string("Waffer")
            content.body = AppText.string("Your Waffer code is \(code). It expires in 10 minutes.")
            content.sound = .default
            let request = UNNotificationRequest(identifier: "waffer.verification",
                                                content: content,
                                                trigger: UNTimeIntervalNotificationTrigger(timeInterval: 2, repeats: false))
            try? await center.add(request)
        }
    }
}

/// Shows notifications (such as the verification code) while the app is open.
final class ForegroundNotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = ForegroundNotificationDelegate()

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
