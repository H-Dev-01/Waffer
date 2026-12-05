//
//  ContentView.swift
//  Waffer
//
//  Root navigation. The list below is a TEMPORARY demo hub so F03 and F08 can
//  be opened and tested; it will be replaced by Home (F01) and Profile (S.5)
//  when the other features are merged. All routes are registered here.
//

import SwiftUI

struct ContentView: View {
    @Environment(AppRouter.self) private var router

    var body: some View {
        @Bindable var router = router
        NavigationStack(path: $router.path) {
            List {
                Section("Offers (placeholder for F01 Home)") {
                    ForEach(SampleData.offers) { offer in
                        NavigationLink(value: AppRoute.offerDetail(offer)) {
                            HStack(spacing: 12) {
                                OfferThumbnail(symbol: offer.symbol, size: 40, dimmed: offer.isExpired())
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(offer.title).font(.subheadline.weight(.semibold))
                                    Text(offer.business.name).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
                Section("Profile (placeholder for S.5)") {
                    NavigationLink(value: AppRoute.myOrders) {
                        Label("My orders", systemImage: "bag")
                    }
                    NavigationLink(value: AppRoute.savedOffers) {
                        Label("Saved offers", systemImage: "bookmark")
                    }
                    NavigationLink(value: AppRoute.notificationSettings) {
                        Label("Notifications", systemImage: "bell")
                    }
                }
            }
            .navigationTitle("Waffer")
            .navigationDestination(for: AppRoute.self) { route in
                switch route {
                case .offerDetail(let offer): OfferDetailPlaceholderView(offer: offer)
                case .reviewOrder(let offer): ReviewOrderView(offer: offer)
                case .reviewOrderWithVoucher(let offer, let voucher):
                    ReviewOrderView(offer: offer, preselectedVoucher: voucher)
                case .orderPlaced(let id): OrderPlacedView(orderID: id)
                case .myOrders: MyOrdersView()
                case .orderStatus(let id): OrderStatusView(orderID: id)
                case .savedOffers: SavedOffersView()
                case .notificationSettings: NotificationSettingsView()
                }
            }
        }
        .tint(WafferTheme.red)
    }
}

#Preview {
    ContentView()
        .environment(AppRouter())
        .environment(OrderStore())
        .environment(SavedOffersStore())
}
