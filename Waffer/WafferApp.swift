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

    init() {
        // BE-0: Firebase and Cloudinary. Without GoogleService-Info.plist the app runs on sample data.
        Backend.configure()
        #if DEBUG
        BackendSeeder.seedIfRequested()
        #endif
    }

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
                // F13: My posts and their reels follow the seller's offers and the admin's decisions.
                .onChange(of: merchantOfferStore.offers, initial: true) {
                    merchantPostStore.sync(with: merchantOfferStore, reels: reelStore, moderation: moderationStore)
                }
                // F02: a shared reel link (waffer://reel/<id>) opens that reel.
                .onOpenURL { router.open($0) }
                .task {
                    // Until BE-1 adds real accounts, sign in anonymously so Firestore rules allow access.
                    await Backend.signInIfLive()
                }
        }
    }
}
