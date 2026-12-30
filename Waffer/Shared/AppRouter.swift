//
//  AppRouter.swift
//  Waffer
//
//  Tab selection plus one navigation stack per tab, so screens can jump
//  between features (e.g. Order Placed -> Order Status, or "Back to home").
//

import SwiftUI

enum AppTab: Hashable {
    case home, reels, rewards, profile
}

enum AppRoute: Hashable {
    // F01 – Deals Browsing, Search, Filters and Offer Details
    case offerDetail(Offer)          // business page (1.6) opened on a specific offer
    case business(Business)          // business page (1.6) showing its current offer
    case search                      // 1.3 / 1.5
    // F03 – Customer Pickup Order Placement and Status
    case reviewOrder(Offer)
    /// Review Order with a wallet voucher already chosen (F04 screen 4.8, "Use in a pickup order").
    case reviewOrderWithVoucher(Offer, Voucher)
    case orderPlaced(UUID)
    case myOrders
    case orderStatus(UUID)
    // F06 – Nearby-Deals Map and List
    case locationPermission          // 6.1
    case nearbyMap                   // 6.2
    // F02 – Deals Reels
    case savedReels
    case savedReel(UUID)             // plays the saved reels, starting at this one
    // F08 – Saved Offers and Expiry Visibility
    case savedOffers
    case notificationSettings
    // F04 – Customer Rewards, Play & Win and Voucher Wallet
    case playAndWin                  // 4.6
    case playCampaign(UUID)          // 4.7 – the wheel or scratch card of one campaign
    case voucherWallet               // 4.8
    // F11 – Basket and checkout
    case basket                      // 11.2
    case checkout                    // 11.3
    case basketOrderPlaced(UUID)     // 11.4
    // AUTH – Profile and account settings
    case accountManagement
    case editProfile
    case changePassword
    case privacy
}

@Observable
final class AppRouter {
    var selectedTab: AppTab = .home
    var homePath: [AppRoute] = []
    var reelsPath: [AppRoute] = []
    var rewardsPath: [AppRoute] = []
    var profilePath: [AppRoute] = []

    /// The navigation stack of the tab that is showing.
    var path: [AppRoute] {
        get {
            switch selectedTab {
            case .home: homePath
            case .reels: reelsPath
            case .rewards: rewardsPath
            case .profile: profilePath
            }
        }
        set {
            switch selectedTab {
            case .home: homePath = newValue
            case .reels: reelsPath = newValue
            case .rewards: rewardsPath = newValue
            case .profile: profilePath = newValue
            }
        }
    }

    func push(_ route: AppRoute) { path.append(route) }

    /// Back to Home (1.1): clears the current stack and the Home stack, then selects Home.
    /// Used by "Back to home", "Find similar offers" and "Browse offers".
    func popToRoot() {
        path.removeAll()
        homePath.removeAll()
        selectedTab = .home
    }

    /// After signing out: the next account starts on Home, not on the last account's order page.
    func clear() {
        homePath.removeAll()
        reelsPath.removeAll()
        rewardsPath.removeAll()
        profilePath.removeAll()
        selectedTab = .home
    }

    /// Replace the current stack, e.g. Order Placed -> My Orders -> Order Status.
    func reset(to routes: [AppRoute]) { path = routes }

    /// Replace the top screen, e.g. Location Permission -> Nearby Map.
    func replaceTop(with route: AppRoute) {
        if !path.isEmpty { path.removeLast() }
        path.append(route)
    }

    // MARK: F02 – shared reel links

    /// A reel the Reels tab should scroll to; ReelsView clears it once shown.
    var reelToShow: UUID?

    /// Opens the Reels tab on one reel.
    func showReel(_ id: UUID) {
        reelsPath.removeAll()
        selectedTab = .reels
        reelToShow = id
    }

    /// Handles a waffer:// link, e.g. waffer://reel/<id> from Share → Copy link (2.4).
    func open(_ url: URL) {
        guard url.scheme == "waffer", url.host() == "reel",
              let id = UUID(uuidString: url.lastPathComponent) else { return }
        showReel(id)
    }
}
