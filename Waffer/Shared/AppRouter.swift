//
//  AppRouter.swift
//  Waffer
//
//  One navigation path shared by the app, so screens can jump between
//  features (e.g. Order Placed -> Order Status, or "Back to home").
//

import SwiftUI

enum AppRoute: Hashable {
    // Placeholder for F01's business page (screen 1.6)
    case offerDetail(Offer)
    // F03 – Customer Pickup Order Placement and Status
    case reviewOrder(Offer)
    case orderPlaced(UUID)
    case myOrders
    case orderStatus(UUID)
    // F08 – Saved Offers and Expiry Visibility
    case savedOffers
    case notificationSettings
}

@Observable
final class AppRouter {
    var path: [AppRoute] = []

    func push(_ route: AppRoute) { path.append(route) }

    func popToRoot() { path.removeAll() }

    /// Replace the whole stack, e.g. Order Placed -> My Orders -> Order Status.
    func reset(to routes: [AppRoute]) { path = routes }
}
