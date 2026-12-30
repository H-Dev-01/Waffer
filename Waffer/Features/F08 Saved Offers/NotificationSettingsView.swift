//
//  NotificationSettingsView.swift
//  Waffer
//
//  F08 – Screen 8.3 Notification Settings
//  Developer: Husain Jaafar (202303186)
//

import SwiftUI
import UserNotifications

struct NotificationSettingsView: View {
    @Environment(SavedOffersStore.self) private var savedOffers
    @Environment(\.scenePhase) private var scenePhase

    @AppStorage(ReminderSetting.newOffersNearby.rawValue) private var newOffersNearby = ReminderSetting.newOffersNearby.defaultValue
    @AppStorage(ReminderSetting.savedBusinesses.rawValue) private var savedBusinesses = ReminderSetting.savedBusinesses.defaultValue
    @AppStorage(ReminderSetting.weeklyDigest.rawValue) private var weeklyDigest = ReminderSetting.weeklyDigest.defaultValue
    @AppStorage(ReminderSetting.voucherExpiry.rawValue) private var voucherExpiry = ReminderSetting.voucherExpiry.defaultValue
    @AppStorage(ReminderSetting.pointsUpdates.rawValue) private var pointsUpdates = ReminderSetting.pointsUpdates.defaultValue
    @AppStorage(ReminderSetting.followedReels.rawValue) private var followedReels = ReminderSetting.followedReels.defaultValue

    /// Read when the screen opens and when the app comes back from Settings, so the
    /// banner is right without touching a switch (F08 test on #52, point 2).
    @State private var permission: UNAuthorizationStatus?

    private var anyReminderOn: Bool {
        newOffersNearby || savedBusinesses || weeklyDigest || voucherExpiry || pointsUpdates || followedReels
    }

    var body: some View {
        List {
            permissionBanner                                                    // top, never behind the tab bar
            Section("Offers") {
                toggle(.newOffersNearby, isOn: $newOffersNearby)                // 2
                toggle(.savedBusinesses, isOn: $savedBusinesses)                // 3
                toggle(.weeklyDigest, isOn: $weeklyDigest)                      // Figma: Weekly digest
            }
            Section {
                toggle(.voucherExpiry, isOn: $voucherExpiry)                    // 4
                toggle(.pointsUpdates, isOn: $pointsUpdates)
            } header: {
                Text("Rewards")
            }
            Section("Reels") {
                toggle(.followedReels, isOn: $followedReels)                    // 5
            }
        }
        .scrollContentBackground(.hidden)
        .wafferScreen("Notifications")
        .task { await refreshPermission() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await refreshPermission() } }
        }
    }

    // MARK: Permission banner

    @ViewBuilder
    private var permissionBanner: some View {
        if permission == .denied {
            Section {
                Label("Notifications are turned off for Waffer. Turn them on in Settings to get reminders.",
                      systemImage: "bell.slash")
                    .font(.footnote)
                    .foregroundStyle(WafferTheme.red)
                    .listRowBackground(WafferTheme.redSoft)
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                .fontWeight(.semibold)
                .foregroundStyle(WafferTheme.red)
                .listRowBackground(WafferTheme.redSoft)
            }
        } else if permission == .notDetermined && anyReminderOn {
            Section {
                Label("Allow notifications so your reminders can reach you.", systemImage: "bell.badge")
                    .font(.footnote)
                    .foregroundStyle(WafferTheme.ink)
                    .listRowBackground(WafferTheme.card)
                Button("Allow notifications") {
                    Task {
                        _ = await ExpiryReminderScheduler.requestPermission()
                        await refreshPermission()
                        ExpiryReminderScheduler.reschedule(savedOffers: savedOffers.items)
                    }
                }
                .fontWeight(.semibold)
                .foregroundStyle(WafferTheme.red)
                .listRowBackground(WafferTheme.card)
            }
        }
    }

    private func refreshPermission() async {
        permission = await ExpiryReminderScheduler.permissionStatus()
    }

    private func toggle(_ setting: ReminderSetting, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: Binding(
            get: { isOn.wrappedValue },
            set: { newValue in
                isOn.wrappedValue = newValue
                Task {
                    // Turning a switch on asks for permission the first time.
                    if newValue { _ = await ExpiryReminderScheduler.requestPermissionIfNeeded() }
                    await refreshPermission()
                    ExpiryReminderScheduler.reschedule(savedOffers: savedOffers.items)
                }
            })) {
            Label {
                VStack(alignment: .leading, spacing: 2) {
                    Text(LocalizedStringKey(setting.title)).font(.subheadline.weight(.semibold))
                    Text(LocalizedStringKey(setting.detail)).font(.caption).foregroundStyle(WafferTheme.muted)
                }
            } icon: {
                Image(systemName: setting.symbol).foregroundStyle(WafferTheme.red)
            }
        }
        .tint(WafferTheme.red)
        .listRowBackground(WafferTheme.card)
    }
}

#Preview {
    NavigationStack { NotificationSettingsView() }
        .environment(SavedOffersStore())
}
