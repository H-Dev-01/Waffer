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
    @State private var rewardsStore = RewardsStore()          // F04
    @State private var pickupSettingsStore = PickupSettingsStore() // F09
    @State private var accountStore = AccountStore()          // AUTH
    @State private var basketStore = BasketStore()            // F11
    @State private var businessAccountStore = BusinessAccountStore() // F12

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
                .environment(rewardsStore)
                .environment(pickupSettingsStore)
                .environment(accountStore)
                .environment(basketStore)
                .environment(businessAccountStore)
                .onAppear {
                    // F09: the seller's pickup settings (9.5) give F03 its pickup times.
                    orderStore.pickupSchedule = { [pickupSettingsStore] business, now in
                        pickupSettingsStore.settings(for: business).map {
                            PickupSchedule(times: $0.isAcceptingOrders ? $0.slotTimes(on: now) : [],
                                           maxOrdersPerSlot: $0.maxOrdersPerSlot)
                        }
                    }
                    // F08: saved offers show the offer as it is now in F01, so a hidden
                    // offer or a changed price isn't used from an old copy.
                    savedOffersStore.currentOffer = { [discoveryStore] id in
                        discoveryStore.offers.first { $0.id == id && $0.isApproved }
                    }
                    // F08: keep expiry reminders in step with the saved list.
                    savedOffersStore.onChange = { items in
                        ExpiryReminderScheduler.reschedule(savedOffers: items)
                    }
                    ExpiryReminderScheduler.reschedule(savedOffers: savedOffersStore.items)
                    // F04: in demo mode, each account keeps its own rewards (#138).
                    accountStore.onUserChange = { rewardsStore.switchAccount(to: $0?.id) }
                    rewardsStore.switchAccount(to: accountStore.currentUser?.id)   // once at launch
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
                // BE-4: the customer's orders, wallet and saved offers, live from Firestore.
                // BE-1: restarted when the account changes, so each account sees its own (#138).
                .task(id: accountStore.currentUser?.uid) { await orderStore.follow() }
                .task(id: accountStore.currentUser?.uid) { await savedOffersStore.follow() }
                // BE-6: Play & Win campaigns. The seller's offers and posts are followed in MerchantRootView.
                .task(id: accountStore.currentUser?.uid) { await campaignStore.follow() }
                // BE-5: points follow Firestore from launch, so Profile is right after a handover.
                .task { rewardsStore.startFollowingIfNeeded() }
        }
    }
}
