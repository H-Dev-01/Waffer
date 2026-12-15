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
    // F08 – Saved Offers and Expiry Visibility
    case savedOffers
    case notificationSettings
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

    /// Replace the current stack, e.g. Order Placed -> My Orders -> Order Status.
    func reset(to routes: [AppRoute]) { path = routes }

    /// Replace the top screen, e.g. Location Permission -> Nearby Map.
    func replaceTop(with route: AppRoute) {
        if !path.isEmpty { path.removeLast() }
        path.append(route)
    }
}
