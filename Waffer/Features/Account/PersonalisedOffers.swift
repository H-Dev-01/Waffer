//
//  PersonalisedOffers.swift
//  Waffer
//
//  AUTH – Privacy › Personalised offers. Keeps F01's `DiscoveryStore.preferredCategories`
//  in step with the switch and the signed-in account's onboarding interests: at launch,
//  after sign-in or sign-out, when the interests change and when the switch changes.
//  Attached once at the root of the app (app shell), so it's right after a restart too.
//

import SwiftUI

private struct PersonalisedOffersSync: ViewModifier {
    @Environment(AccountStore.self) private var account
    @Environment(DiscoveryStore.self) private var discovery
    @AppStorage(PrivacySetting.personalisedOffers.rawValue)
    private var isOn = PrivacySetting.personalisedOffers.defaultValue

    func body(content: Content) -> some View {
        content
            .task { update() }
            .onChange(of: isOn) { update() }
            .onChange(of: account.currentUser?.interests) { update() }
    }

    private func update() {
        discovery.preferredCategories = isOn ? Set(account.currentUser?.interests ?? []) : []
    }
}

extension View {
    /// Sets `DiscoveryStore.preferredCategories` from Personalised offers and the account's interests.
    func syncPersonalisedOffers() -> some View {
        modifier(PersonalisedOffersSync())
    }
}
