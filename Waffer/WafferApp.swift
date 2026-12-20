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
                .onAppear {
                    // F08: keep expiry reminders in step with the saved list.
                    savedOffersStore.onChange = { items in
                        ExpiryReminderScheduler.reschedule(savedOffers: items)
                    }
                    ExpiryReminderScheduler.reschedule(savedOffers: savedOffersStore.items)
                }
                .task {
                    // Until BE-1 adds real accounts, sign in anonymously so Firestore rules allow access.
                    await Backend.signInIfLive()
                }
                // BE-4: the customer's orders, wallet and saved offers, live from Firestore.
                .task { await orderStore.follow() }
                .task { await savedOffersStore.follow() }
        }
    }
}
