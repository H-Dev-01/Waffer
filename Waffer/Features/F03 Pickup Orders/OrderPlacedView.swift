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
    @Environment(\.horizontalSizeClass) private var sizeClass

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
                // On an iPad the tab bar is at the top, over the start of this page.
                .padding(.top, sizeClass == .regular ? 72 : 24)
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
            Text("Order placed").wafferHeadlineFont()
            Text("Order #\(order.number) was sent to \(order.business.name). You'll see it here as soon as they accept it.")
                .font(.subheadline)
                .foregroundStyle(WafferTheme.muted)
                .multilineTextAlignment(.center)
        }
    }

    // 3 Pickup code
    private func pickupCode(_ order: PickupOrder) -> some View {
        VStack(spacing: 8) {
            Text(order.isDelivery ? "Your delivery code" : "Your pickup code").font(.subheadline.weight(.semibold)).foregroundStyle(WafferTheme.gold)
            Text(order.pickupCode.map(String.init).joined(separator: " "))
                .wafferNumberFont(40)
                .foregroundStyle(WafferTheme.ink)
                .accessibilityLabel("Code \(order.pickupCode.map(String.init).joined(separator: " "))")
            Text(order.isDelivery ? "Give this code to the driver" : "Show this code when you collect").font(.caption).foregroundStyle(WafferTheme.ink.opacity(0.7))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
        .background(WafferTheme.goldSoft, in: .rect(cornerRadius: WafferTheme.cornerRadius))
    }

    // 4 Order summary
    private func summary(_ order: PickupOrder) -> some View {
        VStack(spacing: 10) {
            DetailRow(label: "Status", value: order.status.rawValue, valueColor: order.status.badgeForeground)
            if order.isBasketOrder {
                DetailRow(label: order.itemsLabel, value: order.itemLine)
            }
            DetailRow(label: order.fulfilmentLabel, value: order.friendlyPickupTime)
            DetailRow(label: order.paymentLabel, value: order.price.total.bd,
                      valueColor: order.isPaid ? WafferTheme.green : WafferTheme.ink)
            DetailRow(label: order.pointsLabel, value: "+\(order.price.points)", valueColor: WafferTheme.green)
        }
        .wafferCard()
    }
}

#Preview("Offer order") {
    let store = OrderStore()
    let order = try! store.placeOrder(offer: SampleData.machboos, quantity: 1,
                                      slot: store.slots(for: SampleData.ummAli)[0], voucher: nil)
    return NavigationStack {
        OrderPlacedView(orderID: order.id)
    }
    .environment(store)
    .environment(AppRouter())
}

#Preview("Basket order, delivery, paid (F11)") {
    let store = OrderStore()
    let order = try! store.placeBasketOrder(
        business: SampleData.ummAli,
        lines: [OrderLine(itemID: UUID(), name: "Machboos tray", symbol: "fork.knife", quantity: 2, listPrice: 6, unitPrice: 4.8),
                OrderLine(itemID: UUID(), name: "Luqaimat (12 pcs)", quantity: 1, listPrice: 1.5)],
        offer: SampleData.machboos, slot: nil, fulfilment: .delivery,
        deliveryAddress: "Flat 4, Building 210, Road 3803, Block 338, Adliya", deliveryFee: 1, payment: .benefitPay)
    return NavigationStack {
        OrderPlacedView(orderID: order.id)
    }
    .environment(store)
    .environment(AppRouter())
}
