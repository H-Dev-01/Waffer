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
                    ForEach(Tab.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)

                switch tab {
                case .active:
                    if store.activeOrders.isEmpty {
                        emptyState("No active orders",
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
                        emptyState("No past orders", message: "Collected and rejected orders will show here.")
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
        .background(.white, in: .rect(cornerRadius: WafferTheme.cornerRadius))
        .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius).stroke(WafferTheme.border))
    }

    private func emptyState(_ title: String, message: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "bag").font(.largeTitle).foregroundStyle(WafferTheme.red)
            Text(title).font(.headline)
            Text(message).font(.subheadline).foregroundStyle(WafferTheme.muted).multilineTextAlignment(.center)
        }
        .padding(.vertical, 24)
        .frame(maxWidth: .infinity)
    }
}

private struct OrderRow: View {
    let order: PickupOrder

    private var subtitle: String {
        switch order.status {
        case .collected: "#\(order.number) · Collected"
        case .rejected: "#\(order.number) · \(order.rejectionReason ?? "Rejected")"
        case .cancelled: "#\(order.number) · Cancelled"
        default: "#\(order.number) · \(order.friendlyPickupTime)"
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            OfferThumbnail(symbol: order.offer.symbol, size: 46, dimmed: !order.status.isActive)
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
