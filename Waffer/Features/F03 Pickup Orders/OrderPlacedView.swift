//
//  OrderPlacedView.swift
//  Waffer
//
//  F03 – Screen 3.3 Order Placed (success state)
//  Figma: OrderPlaced_Husain_202303186
//  Developer: Husain Jaafar (202303186)
//

import SwiftUI

struct OrderPlacedView: View {
    @Environment(OrderStore.self) private var store
    @Environment(AppRouter.self) private var router

    let orderID: UUID

    /// Flipped once when the screen appears, so the success haptic fires
    /// (`orderID` never changes, so it can't be the trigger – review fix).
    @State private var celebrate = false

    var body: some View {
        ScrollView {
            if let order = store.order(id: orderID) {
                VStack(spacing: 20) {
                    header(order)
                    pickupCode(order)
                    summary(order)
                    VStack(spacing: 12) {
                        Button("Track order") {
                            router.reset(to: [.myOrders, .orderStatus(order.id)])
                        }
                        .buttonStyle(.wafferPrimary)

                        Button("Back to home") { router.popToRoot() }
                            .buttonStyle(.wafferSecondary)
                    }
                }
                .padding(16)
                .padding(.top, 24)
            } else {
                ContentUnavailableView("Order not found", systemImage: "bag")
            }
        }
        .background(WafferTheme.cream.ignoresSafeArea())
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
        .sensoryFeedback(.success, trigger: celebrate)
        .onAppear { celebrate = true }
    }

    // 1–2 Success icon, title and message
    private func header(_ order: PickupOrder) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "checkmark")
                .font(.title.weight(.semibold))
                .foregroundStyle(WafferTheme.white)
                .frame(width: 72, height: 72)
                .background(WafferTheme.red, in: .circle)
                .accessibilityHidden(true)
            Text("Order placed").font(.wafferHeadline())
            Text("Order #\(order.number) was sent to \(order.business.name). We'll tell you when they accept it.")
                .font(.subheadline)
                .foregroundStyle(WafferTheme.muted)
                .multilineTextAlignment(.center)
        }
    }

    // 3 Pickup code
    private func pickupCode(_ order: PickupOrder) -> some View {
        VStack(spacing: 8) {
            Text("Your pickup code").font(.subheadline.weight(.semibold)).foregroundStyle(WafferTheme.gold)
            Text(order.pickupCode.map(String.init).joined(separator: " "))
                .font(.wafferNumber(40))
                .foregroundStyle(WafferTheme.ink)
                .accessibilityLabel("Pickup code \(order.pickupCode.map(String.init).joined(separator: " "))")
            Text("Show this code when you collect").font(.caption).foregroundStyle(WafferTheme.ink.opacity(0.7))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
        .background(WafferTheme.goldSoft, in: .rect(cornerRadius: WafferTheme.cornerRadius))
    }

    // 4 Order summary
    private func summary(_ order: PickupOrder) -> some View {
        VStack(spacing: 10) {
            DetailRow(label: "Status", value: order.status.rawValue, valueColor: order.status.badgeForeground)
            DetailRow(label: "Pickup", value: order.friendlyPickupTime)
            DetailRow(label: "Pay at pickup", value: order.price.total.bd)
            DetailRow(label: "Points on collection", value: "+\(order.price.points)", valueColor: WafferTheme.green)
        }
        .wafferCard()
    }
}

#Preview {
    let store = OrderStore()
    let order = try! store.placeOrder(offer: SampleData.machboos, quantity: 1,
                                      slot: store.slots(for: SampleData.ummAli)[0], voucher: nil)
    return NavigationStack {
        OrderPlacedView(orderID: order.id)
    }
    .environment(store)
    .environment(AppRouter())
}
