//
//  MyOrdersView.swift
//  Waffer
//
//  F03 – Screen 3.4 My Orders
//  Figma: MyOrders_Husain_202303186
//  Developer: Husain Jaafar (202303186)
//

import SwiftUI

struct MyOrdersView: View {
    @Environment(OrderStore.self) private var store
    @Environment(AppRouter.self) private var router

    enum Tab: String, CaseIterable, Identifiable {
        case active = "Active", past = "Past"
        var id: Self { self }
    }

    @State private var tab: Tab = .active

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // 2 Active / Past switch
                Picker("Orders", selection: $tab) {
                    ForEach(Tab.allCases) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
                }
                .pickerStyle(.segmented)

                switch tab {
                case .active:
                    if store.activeOrders.isEmpty {
                        WafferEmptyState(symbol: "bag", title: "No active orders",
                                         message: "Orders you place for pickup will show here until you collect them.")
                    } else {
                        orderList(store.activeOrders)
                    }
                    // 5 Earlier orders stay visible under the active ones
                    if !store.pastOrders.isEmpty {
                        VStack(spacing: 10) {
                            Text("Earlier").sectionLabel()
                            orderList(Array(store.pastOrders.prefix(3)))
                        }
                    }
                case .past:
                    if store.pastOrders.isEmpty {
                        WafferEmptyState(symbol: "clock.arrow.circlepath", title: "No past orders",
                                         message: "Collected and rejected orders will show here.")
                    } else {
                        orderList(store.pastOrders)
                    }
                }
            }
            .padding(16)
        }
        .wafferScreen("My orders")
    }

    private func orderList(_ orders: [PickupOrder]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(orders.enumerated()), id: \.element.id) { index, order in
                // 3 / 6 Tap opens Order Status (or Order Rejected)
                Button { router.push(.orderStatus(order.id)) } label: {
                    OrderRow(order: order)
                }
                .buttonStyle(.plain)
                if index < orders.count - 1 { Divider() }
            }
        }
        .background(WafferTheme.card, in: .rect(cornerRadius: WafferTheme.cornerRadius))
        .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius).stroke(WafferTheme.border))
    }
}

private struct OrderRow: View {
    let order: PickupOrder

    /// In Arabic the line starts with a right-to-left mark and keeps "#W-1042" together. Otherwise
    /// the Latin "W" makes the whole line read left to right, with the time in the wrong place.
    private var number: String {
        AppText.isArabic ? "\u{200F}\u{2066}#\(order.number)\u{2069}" : "#\(order.number)"
    }

    private var subtitle: String {
        switch order.status {
        case .collected: "\(number) · \(AppText.translated("Collected"))"
        case .rejected: "\(number) · \(AppText.translated(order.rejectionReason ?? "Rejected"))"
        case .cancelled: "\(number) · \(AppText.translated("Cancelled"))"
        default: "\(number) · \(order.friendlyPickupTime)"
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            // A basket order can hold several items, so it shows the business's photo.
            OfferThumbnail(symbol: order.offer.symbol, photoID: order.lines.isEmpty ? order.offer.id : order.business.id,
                           size: 46, dimmed: !order.status.isActive)
            VStack(alignment: .leading, spacing: 2) {
                Text(order.business.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(order.status.isActive ? WafferTheme.ink : WafferTheme.muted)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(WafferTheme.muted)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            StatusBadge(status: order.status) // 4 Status badge
        }
        .padding(12)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the order status")
    }
}

#Preview {
    NavigationStack {
        MyOrdersView()
    }
    .environment(OrderStore())
    .environment(AppRouter())
}
