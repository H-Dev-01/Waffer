//
//  ContentView.swift
//  Waffer
//
//  Root of the customer app: the tab bar (Home, Reels, Rewards, Profile) with
//  one navigation stack per tab. Every screen that can be pushed is registered
//  once in `wafferDestinations()`, so any tab can open any screen.
//
//  Rewards (F04 – Abbas Naser) and Profile (S.5) are placeholders until
//  those features are merged. The admin console (F07) is AdminRootView; the
//  seller side of the app (F05, F09, F10) is in MerchantShell.swift.
//

import SwiftUI

struct ContentView: View {
    @AppStorage("app.mode") private var mode: AppMode = .customer

    var body: some View {
        Group {
            switch mode {
            case .customer: CustomerRootView()
            case .merchant: MerchantRootView()   // F05 / F09 / F10 – see MerchantShell.swift
            case .admin: AdminRootView()         // F07 – Waffer staff
            }
        }
        .transition(.opacity)
        .animation(.default, value: mode)
    }
}

/// The customer app's tab bar.
struct CustomerRootView: View {
    @Environment(AppRouter.self) private var router

    var body: some View {
        @Bindable var router = router
        TabView(selection: $router.selectedTab) {
            Tab("Home", systemImage: "house", value: AppTab.home) {
                NavigationStack(path: $router.homePath) {
                    HomeView().wafferDestinations()
                }
            }
            Tab("Reels", systemImage: "play.circle", value: AppTab.reels) {
                NavigationStack(path: $router.reelsPath) {
                    ReelsView().wafferDestinations()      // F02
                }
            }
            Tab("Rewards", systemImage: "star", value: AppTab.rewards) {
                NavigationStack(path: $router.rewardsPath) {
                    ComingSoonView(title: "Rewards", symbol: "gift",
                                   message: "Play & win and your voucher wallet arrive with F04.")
                        .wafferDestinations()
                }
            }
            Tab("Profile", systemImage: "person", value: AppTab.profile) {
                NavigationStack(path: $router.profilePath) {
                    ProfileView().wafferDestinations()
                }
            }
        }
        .tint(WafferTheme.red)
    }
}

extension View {
    /// Registers every pushable screen of the customer app.
    func wafferDestinations() -> some View {
        navigationDestination(for: AppRoute.self) { route in
            switch route {
            // F01
            case .offerDetail(let offer): BusinessPageView(business: offer.business, preferredOffer: offer)
            case .business(let business): BusinessPageView(business: business)
            case .search: SearchView()
            // F03
            case .reviewOrder(let offer): ReviewOrderView(offer: offer)
            case .reviewOrderWithVoucher(let offer, let voucher):
                ReviewOrderView(offer: offer, preselectedVoucher: voucher)
            case .orderPlaced(let id): OrderPlacedView(orderID: id)
            case .myOrders: MyOrdersView()
            case .orderStatus(let id): OrderStatusView(orderID: id)
            // F02
            case .savedReels: SavedReelsView()
            case .savedReel(let id): SavedReelPlayerView(startAt: id)
            // F06
            case .locationPermission: LocationPermissionView()
            case .nearbyMap: NearbyMapView()
            // F08
            case .savedOffers: SavedOffersView()
            case .notificationSettings: NotificationSettingsView()
            }
        }
    }
}

/// Placeholder tab for a feature that hasn't been merged yet.
private struct ComingSoonView: View {
    let title: String
    let symbol: String
    let message: String

    var body: some View {
        ContentUnavailableView(title, systemImage: symbol, description: Text(message))
            .background(WafferTheme.cream.ignoresSafeArea())
            .navigationTitle(title)
    }
}

/// TEMPORARY Profile (S.5): links to the features that live under Profile.
private struct ProfileView: View {
    @Environment(DiscoveryStore.self) private var discovery
    @AppStorage("profile.firstName") private var firstName = ""
    @AppStorage("app.mode") private var mode: AppMode = .customer

    var body: some View {
        List {
            Section("Your name") {
                TextField("First name", text: $firstName)
                    .textContentType(.givenName)
            }
            Section("Activity") {
                NavigationLink(value: AppRoute.myOrders) { Label("My orders", systemImage: "bag") }
                NavigationLink(value: AppRoute.savedOffers) { Label("Saved offers", systemImage: "bookmark") }
                NavigationLink(value: AppRoute.savedReels) { Label("Saved reels", systemImage: "play.square.stack") }
                NavigationLink(value: AppRoute.notificationSettings) { Label("Notifications", systemImage: "bell") }
            }
            Section("Selling on Waffer") {
                Button {
                    withAnimation { mode = .merchant }
                } label: {
                    Label("Switch to seller account", systemImage: "storefront")
                }
            }
            Section {
                Button {
                    withAnimation { mode = .admin }
                } label: {
                    Label("Admin console", systemImage: "checkmark.shield")
                }
            } header: {
                Text("Waffer staff")
            } footer: {
                Text("For the Waffer moderation team. Requires staff sign-in once accounts are connected.")
            }
            Section("Favourite businesses") {
                let favourites = discovery.businesses.filter { discovery.isFavourite($0) }
                if favourites.isEmpty {
                    Text("Tap the heart on a business page to add it here.")
                        .font(.subheadline)
                        .foregroundStyle(WafferTheme.muted)
                }
                ForEach(favourites) { business in
                    NavigationLink(value: AppRoute.business(business)) {
                        Label(business.name, systemImage: "heart.fill")
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(WafferTheme.cream.ignoresSafeArea())
        .navigationTitle("Profile")
    }
}

#Preview {
    ContentView()
        .environment(AppRouter())
        .environment(MerchantRouter())
        .environment(MerchantOfferStore())
        .environment(CampaignStore())
        .environment(MerchantPostStore())
        .environment(DiscoveryStore())
        .environment(LocationService())
        .environment(OrderStore())
        .environment(SavedOffersStore())
        .environment(ReelStore())
        .environment(ModerationStore())
}
