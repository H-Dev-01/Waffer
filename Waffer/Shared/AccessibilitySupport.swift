//
//  AccessibilitySupport.swift
//  Waffer
//
//  REL-2 (#51): small helpers for VoiceOver and large text that any screen can use.
//  Developer: Hussain Mohammed (202402183)
//

import SwiftUI

enum VoiceOver {
    /// Reads a message out loud, e.g. the first problem in a form. Does nothing when VoiceOver is off.
    static func say(_ message: String) {
        Task {
            // After the tapped button has been read, so VoiceOver doesn't skip the message.
            try? await Task.sleep(for: .milliseconds(300))
            AccessibilityNotification.Announcement(message).post()
        }
    }
}

extension View {
    /// Reads a message out loud when it appears, e.g. a sign-in error or "Profile updated".
    /// Without this, someone using VoiceOver isn't told that something changed on the screen.
    func announces(_ message: String?) -> some View {
        onChange(of: message) { _, newMessage in
            if let newMessage { VoiceOver.say(newMessage) }
        }
    }

    /// An icon in a fixed circle or square: it stops growing at xxxLarge so it stays inside, and
    /// VoiceOver skips it, because the text next to it says the same.
    func decorativeIcon() -> some View {
        dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .accessibilityHidden(true)
    }

    /// Makes a small button easier to tap without moving anything. Use it on the button's label.
    func tapArea(_ extra: CGFloat) -> some View {
        padding(extra)
            .contentShape(.rect)
            .padding(-extra)
    }
}
