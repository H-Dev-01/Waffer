//
//  MerchantShell.swift
//  Waffer
//
//  The seller side of the app: its own tab bar (Offers, Orders, Posts, Rewards)
//  and navigation, separate from the customer app. Switch between the two
//  from Profile (customer) or the seller header (merchant).
//
//  Offers – F05 (Mohamed Aswad) · Rewards – F10 (Mohamed Aswad)
//  Posts – F13 (Mohamed Aswad) · Orders – F09 (Abbas Naser)
//

import SwiftUI

/// Which side of the app is showing. Stored with @AppStorage("app.mode").
enum AppMode: String {
    case customer, merchant
    case admin   // Waffer staff – F07 (see AdminHomeView.swift)
}

enum MerchantTab: Hashable {
    case offers, orders, posts, rewards
}

enum MerchantRoute: Hashable {
    // F05
    case offerForm(UUID?)        // 5.2 – nil for a new offer
    case offerMedia(UUID)        // 5.3
    case offerSubmitted(UUID)    // 5.4
    // F10
    case campaignForm(UUID?)     // 10.2 – nil for a new campaign
    case campaignSummary(UUID)   // 10.3
    // F13
    case postInsights(UUID)      // 13.3 / 13.4
    // F09
    case pickupSettings          // 9.5 – also opened from F12's "Set up" step
    case merchantOrder(UUID)     // 9.2 – order detail, reject (9.3) and handover (9.4)
}

@Observable
final class MerchantRouter {
    var selectedTab: MerchantTab = .offers
    var offersPath: [MerchantRoute] = []
    var ordersPath: [MerchantRoute] = []
    var postsPath: [MerchantRoute] = []
    var rewardsPath: [MerchantRoute] = []

    var path: [MerchantRoute] {
        get {
            switch selectedTab {
            case .offers: offersPath
            case .orders: ordersPath
            case .posts: postsPath
            case .rewards: rewardsPath
            }
        }
        set {
            switch selectedTab {
            case .offers: offersPath = newValue
            case .orders: ordersPath = newValue
            case .posts: postsPath = newValue
            case .rewards: rewardsPath = newValue
            }
        }
    }

    func push(_ route: MerchantRoute) { path.append(route) }
    func popToRoot() { path.removeAll() }
    func reset(to routes: [MerchantRoute]) { path = routes }
}

struct MerchantRootView: View {
    @Environment(MerchantRouter.self) private var router
    @Environment(MerchantOfferStore.self) private var offers
    @Environment(MerchantPostStore.self) private var posts
    @Environment(CampaignStore.self) private var campaigns

    var body: some View {
        @Bindable var router = router
        TabView(selection: $router.selectedTab) {
            Tab("Offers", systemImage: "tag", value: MerchantTab.offers) {
                NavigationStack(path: $router.offersPath) {
                    MyOffersView().merchantDestinations()
                }
            }
            Tab("Orders", systemImage: "list.bullet.rectangle", value: MerchantTab.orders) {
                NavigationStack(path: $router.ordersPath) {
                    OrderQueueView().merchantDestinations()   // F09
                }
            }
            Tab("Posts", systemImage: "play.circle", value: MerchantTab.posts) {
                NavigationStack(path: $router.postsPath) {
                    MyPostsView().merchantDestinations()
                }
            }
            Tab("Rewards", systemImage: "gift", value: MerchantTab.rewards) {
                NavigationStack(path: $router.rewardsPath) {
                    RewardCampaignsView().merchantDestinations()
                }
            }
        }
        .tint(WafferTheme.red)
        .toolbarVisibility(.hidden, for: .tabBar)                 // Figma uses its own icon-only bar
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if showsTabBar { MerchantTabBar(selection: $router.selectedTab) }
        }
        .animation(.default, value: showsTabBar)
        // BE-6: the seller's offers, posts and campaigns, live from Firestore while this side is open.
        .task { await offers.follow() }
        .task(id: offers.business.id) { await posts.follow(businessID: offers.business.id) }
        .onChange(of: offers.business, initial: true) { campaigns.sellerBusiness = offers.business }
    }

    /// Visible on the four tab roots and on "Sent for review"; hidden on forms and detail screens.
    private var showsTabBar: Bool {
        guard let last = router.path.last else { return true }
        if case .offerSubmitted = last { return true }
        return false
    }
}

extension View {
    /// Registers every pushable screen of the seller app.
    func merchantDestinations() -> some View {
        navigationDestination(for: MerchantRoute.self) { route in
            Group {
                switch route {
                case .offerForm(let id): OfferFormView(offerID: id)
                case .offerMedia(let id): AddMediaView(offerID: id)
                case .offerSubmitted(let id): OfferSubmittedView(offerID: id)
                case .campaignForm(let id): CampaignFormView(campaignID: id)
                case .campaignSummary(let id): CampaignSummaryView(campaignID: id)
                case .postInsights(let id): PostInsightsView(postID: id)
                case .pickupSettings: PickupSettingsView()
                case .merchantOrder(let id): MerchantOrderDetailView(orderID: id)
                }
            }
            .toolbarVisibility(.hidden, for: .tabBar)   // the seller tab bar is drawn by MerchantRootView
        }
    }
}

private struct MerchantComingSoon: View {
    let title: String
    let symbol: String
    let message: String

    var body: some View {
        ContentUnavailableView(title, systemImage: symbol, description: Text(message))
            .background(WafferTheme.cream.ignoresSafeArea())
            .navigationTitle(title)
    }
}

/// Seller header: business photo, name and account type, with a menu to
/// switch back to the customer app (screen 5.1, element 1).
struct SellerHeader: View {
    let business: Business
    @AppStorage("app.mode") private var mode: AppMode = .merchant

    var body: some View {
        Menu {
            Button("Switch to customer app", systemImage: "person.crop.circle") {
                withAnimation { mode = .customer }
            }
        } label: {
            HStack(spacing: 10) {
                ArtworkView(symbol: business.symbol, photoID: business.id, cornerRadius: 20, symbolScale: 0.45)
                    .frame(width: 40, height: 40)
                    .clipShape(.circle)
                VStack(alignment: .leading, spacing: 1) {
                    Text(business.name).font(.headline).foregroundStyle(WafferTheme.ink)
                    Text("Seller account · \(business.area.name)").font(.caption).foregroundStyle(WafferTheme.muted)
                }
                Image(systemName: "chevron.down").font(.caption2.weight(.bold)).foregroundStyle(WafferTheme.muted)
            }
        }
        .accessibilityLabel("\(business.name), seller account")
        .accessibilityHint("Switch to the customer app")
    }
}
