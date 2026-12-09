//
//  NotificationSettingsView.swift
//  Waffer
//
//  F08 – Screen 8.3 Notification Settings
//  Developer: Husain Jaafar (202303186)
//

import SwiftUI

struct NotificationSettingsView: View {
    @Environment(SavedOffersStore.self) private var savedOffers

    @AppStorage(ReminderSetting.newOffersNearby.rawValue) private var newOffersNearby = ReminderSetting.newOffersNearby.defaultValue
    @AppStorage(ReminderSetting.savedBusinesses.rawValue) private var savedBusinesses = ReminderSetting.savedBusinesses.defaultValue
    @AppStorage(ReminderSetting.voucherExpiry.rawValue) private var voucherExpiry = ReminderSetting.voucherExpiry.defaultValue
    @AppStorage(ReminderSetting.pointsUpdates.rawValue) private var pointsUpdates = ReminderSetting.pointsUpdates.defaultValue
    @AppStorage(ReminderSetting.followedReels.rawValue) private var followedReels = ReminderSetting.followedReels.defaultValue

    @State private var permissionDenied = false

    var body: some View {
        List {
            Section("Offers") {
                toggle(.newOffersNearby, isOn: $newOffersNearby)                // 2
                toggle(.savedBusinesses, isOn: $savedBusinesses)                // 3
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
            if permissionDenied {
                Section {
                    Label("Notifications are turned off for Waffer. Turn them on in Settings to get reminders.",
                          systemImage: "bell.slash")
                        .font(.footnote)
                        .foregroundStyle(WafferTheme.red)
                        .listRowBackground(WafferTheme.card)
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                    .listRowBackground(WafferTheme.card)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .wafferScreen("Notifications")
        .onChange(of: savedBusinesses) { _, _ in
            ExpiryReminderScheduler.reschedule(savedOffers: savedOffers.items)
        }
    }

    private func toggle(_ setting: ReminderSetting, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: Binding(
            get: { isOn.wrappedValue },
            set: { newValue in
                isOn.wrappedValue = newValue
                guard newValue else { return }
                Task {
                    permissionDenied = !(await ExpiryReminderScheduler.requestPermission())
                    ExpiryReminderScheduler.reschedule(savedOffers: savedOffers.items)
                }
            })) {
            Label {
                VStack(alignment: .leading, spacing: 2) {
                    Text(setting.title).font(.subheadline.weight(.semibold))
                    Text(setting.detail).font(.caption).foregroundStyle(WafferTheme.muted)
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
