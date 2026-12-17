//
//  WafferApp.swift
//  Waffer
//

import SwiftUI

@main
struct WafferApp: App {
    @State private var router = AppRouter()
    @State private var orderStore = OrderStore()
    @State private var savedOffersStore = SavedOffersStore()
    @State private var discoveryStore = DiscoveryStore()     // F01 / F06
    @State private var locationService = LocationService()   // F06
    @State private var reelStore = ReelStore()                // F02
    @State private var moderationStore = ModerationStore()    // F07
    @State private var merchantRouter = MerchantRouter()      // seller app
    @State private var merchantOfferStore = MerchantOfferStore() // F05
    @State private var campaignStore = CampaignStore()        // F10
    @State private var merchantPostStore = MerchantPostStore() // F13

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(router)
                .environment(orderStore)
                .environment(savedOffersStore)
                .environment(discoveryStore)
                .environment(locationService)
                .environment(reelStore)
                .environment(moderationStore)
                .environment(merchantRouter)
                .environment(merchantOfferStore)
                .environment(campaignStore)
                .environment(merchantPostStore)
                .onAppear {
                    // F08: keep expiry reminders in step with the saved list.
                    savedOffersStore.onChange = { items in
                        ExpiryReminderScheduler.reschedule(savedOffers: items)
                    }
                    ExpiryReminderScheduler.reschedule(savedOffers: savedOffersStore.items)
                }
                // F02: a shared reel link (waffer://reel/<id>) opens that reel.
                .onOpenURL { router.open($0) }
        }
    }
}
