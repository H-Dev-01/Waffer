//
//  OrderStatusView.swift
//  Waffer
//
//  F03 – Screens 3.5 Order Status and 3.6 Order Rejected
//  Figma: OrderStatus_Husain_202303186, OrderRejected_Husain_202303186
//  Developer: Husain Jaafar (202303186)
//

import SwiftUI

struct OrderStatusView: View {
    @Environment(OrderStore.self) private var store
    @Environment(AppRouter.self) private var router
    @Environment(\.dismiss) private var dismiss

    let orderID: UUID

    @State private var confirmingCancel = false

    var body: some View {
        Group {
            if let order = store.order(id: orderID) {
                ScrollView {
                    VStack(spacing: 16) {
                        StatusTimeline(status: order.status)
                        switch order.status {
                        case .rejected, .cancelled:
                            rejectedContent(order)
                        default:
                            activeContent(order)
                        }
                    }
                    .padding(16)
                }
                .wafferScreen(AppText.string("Order #\(order.number)"), trailing: demoMenu(order))
                .confirmationDialog("Cancel this order?", isPresented: $confirmingCancel, titleVisibility: .visible) {
                    Button("Cancel order", role: .destructive) { store.cancel(orderID: order.id) }
                    Button("Keep order", role: .cancel) {}
                } message: {
                    Text(order.isPaid ? order.refundNote
                                      : AppText.string("Nothing has been charged. Any voucher you used goes back to your wallet."))
                }
            } else {
                ContentUnavailableView("Order not found", systemImage: "bag")
                    .wafferScreen("Order")
            }
        }
    }

    // MARK: 3.5 Order Status

    @ViewBuilder
    private func activeContent(_ order: PickupOrder) -> some View {
        // 3 Pickup code (QR + 4 digits)
        HStack(spacing: 16) {
            PickupQRCode(text: "WAFFER:\(order.number):\(order.pickupCode)")
                .frame(width: 92, height: 92)
                .padding(4)
                .background(WafferTheme.white, in: .rect(cornerRadius: 8))   // QR stays black on white so it scans in dark mode
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(WafferTheme.border))
            VStack(alignment: .leading, spacing: 4) {
                Text(order.isDelivery ? "Delivery code" : "Pickup code").font(.subheadline).foregroundStyle(WafferTheme.muted)
                Text(order.pickupCode)
                    .wafferNumberFont(36)
                    .kerning(3)
                Text(order.isDelivery ? "Give this code to the driver when your order arrives."
                                       : "The seller enters this code to hand over your order.")
                    .font(.caption).foregroundStyle(WafferTheme.muted)
            }
        }
        .wafferCard()

        // 4–5 Pickup details and directions
        VStack(spacing: 10) {
            DetailRow(label: "From", value: order.business.name)
            if order.isBasketOrder {
                DetailRow(label: order.itemsLabel, value: order.itemLine)
            }
            DetailRow(label: order.isDelivery ? "Delivery" : "When", value: order.friendlyPickupTime)
            if let address = order.deliveryAddress {
                DetailRow(label: "Deliver to", value: address)
            }
            DetailRow(label: order.paymentLabel, value: order.price.total.bd,
                      valueColor: order.isPaid ? WafferTheme.green : WafferTheme.ink)
            if !order.isDelivery {   // a delivery comes to the customer, so no directions
                Divider()
                Button { Directions.open(to: order.business) } label: {
                    Label("Get directions", systemImage: "location")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(WafferTheme.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .wafferCard()

        Text(order.statusExplanation)
            .font(.subheadline)
            .foregroundStyle(WafferTheme.ink)
            .frame(maxWidth: .infinity, alignment: .leading)

        // 6 Cancel note
        if order.canCancel {
            Button("Cancel order") { confirmingCancel = true }
                .buttonStyle(.wafferSecondary)
            note("You can cancel until the seller accepts your order.")
        } else if order.status != .collected {
            note("The seller has accepted your order, so it can no longer be cancelled.")
        }
    }

    // MARK: 3.6 Order Rejected

    @ViewBuilder
    private func rejectedContent(_ order: PickupOrder) -> some View {
        // 2 Rejection banner
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.circle").foregroundStyle(WafferTheme.red)
            VStack(alignment: .leading, spacing: 4) {
                Text(order.status == .cancelled ? "You cancelled this order"
                                                : "Rejected by \(order.business.name)")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(WafferTheme.red)
                Text(bannerMessage(order))
                    .font(.subheadline)
                    .foregroundStyle(WafferTheme.ink)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WafferTheme.redSoft, in: .rect(cornerRadius: WafferTheme.cornerRadius))

        // 3 Order details
        VStack(spacing: 10) {
            DetailRow(label: order.itemsLabel, value: order.itemLine)
            DetailRow(label: order.fulfilmentLabel, value: order.friendlyPickupTime)
            DetailRow(label: "Status", value: order.status.rawValue, valueColor: WafferTheme.red)
        }
        .wafferCard()

        // 4–5 Actions
        Button("Find similar offers") { router.popToRoot() }
            .buttonStyle(.wafferPrimary)
        Button("Back to my orders") { backToMyOrders() }
            .buttonStyle(.wafferSecondary)
    }

    private func bannerMessage(_ order: PickupOrder) -> String {
        let reason = order.rejectionReason.map { AppText.string("Reason: \(AppText.translated($0))") + " " } ?? ""
        let charge: String
        if order.isPaid {
            charge = order.refundNote
        } else if order.voucher != nil {
            charge = AppText.string("Your voucher is back in your wallet and nothing was charged.")
        } else {
            charge = AppText.string("Nothing was charged.")
        }
        return reason + charge
    }

    private func backToMyOrders() {
        if router.path.dropLast().last == .myOrders {
            dismiss()
        } else {
            router.reset(to: [.myOrders])
        }
    }

    private func note(_ text: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.circle")
            Text(text)
        }
        .font(.caption)
        .foregroundStyle(WafferTheme.muted)
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WafferTheme.beige, in: .rect(cornerRadius: 12))
    }

    // MARK: Demo controls

    /// In demo mode this menu lets the tester play the seller's part: accept, mark ready,
    /// collect or reject. With Firebase the seller does it in their own app (F09); the
    /// security rules (BE-7) only let a customer cancel, so the menu is hidden there.
    private func demoMenu(_ order: PickupOrder) -> AnyView? {
        #if DEBUG
        guard !Backend.isLive, order.status.isActive else { return nil }
        return AnyView(
            Menu {
                Section("Simulate seller (until F09 is merged)") {
                    if order.status == .placed {
                        Button("Accept") { store.updateStatus(orderID: order.id, to: .accepted) }
                        Button("Reject – sold out", role: .destructive) {
                            store.reject(orderID: order.id, reason: "\(order.offer.itemName) is sold out for today.")
                        }
                    }
                    if order.status == .accepted {
                        Button("Mark ready") { store.updateStatus(orderID: order.id, to: .ready) }
                    }
                    if order.status == .ready {
                        Button("Mark collected") { store.updateStatus(orderID: order.id, to: .collected) }
                    }
                }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .accessibilityLabel("Simulate seller")
        )
        #else
        return nil
        #endif
    }
}

#Preview("Offer order") {
    let store = OrderStore()
    let order = try! store.placeOrder(offer: SampleData.machboos, quantity: 1,
                                      slot: store.slots(for: SampleData.ummAli)[0],
                                      voucher: SampleData.vouchers.first)
    return NavigationStack {
        OrderStatusView(orderID: order.id)
    }
    .environment(store)
    .environment(AppRouter())
}

#Preview("Basket order, pickup, cash (F11)") {
    let store = OrderStore()
    let order = try! store.placeBasketOrder(
        business: SampleData.ummAli,
        lines: [OrderLine(itemID: UUID(), name: "Machboos tray", symbol: "fork.knife", quantity: 1, listPrice: 6, unitPrice: 4.8),
                OrderLine(itemID: UUID(), name: "Luqaimat (12 pcs)", quantity: 2, listPrice: 1.5)],
        offer: SampleData.machboos, slot: store.slots(for: SampleData.ummAli)[0],
        fulfilment: .pickup, payment: .cash)
    return NavigationStack {
        OrderStatusView(orderID: order.id)
    }
    .environment(store)
    .environment(AppRouter())
}

#Preview("Basket order, delivery, paid, on its way (F11)") {
    let store = OrderStore()
    let order = try! store.placeBasketOrder(
        business: SampleData.ummAli,
        lines: [OrderLine(itemID: UUID(), name: "Machboos tray", symbol: "fork.knife", quantity: 2, listPrice: 6, unitPrice: 4.8),
                OrderLine(itemID: UUID(), name: "Luqaimat (12 pcs)", quantity: 1, listPrice: 1.5)],
        offer: SampleData.machboos, slot: nil,
        fulfilment: .delivery, deliveryAddress: "Flat 12, Building 345, Road 4012, Muharraq",
        deliveryFee: 1, payment: .benefitPay)
    store.updateStatus(orderID: order.id, to: .accepted)
    store.updateStatus(orderID: order.id, to: .ready)
    return NavigationStack {
        OrderStatusView(orderID: order.id)
    }
    .environment(store)
    .environment(AppRouter())
}

#Preview("Basket order, delivery, paid, rejected (F11)") {
    let store = OrderStore()
    let order = try! store.placeBasketOrder(
        business: SampleData.ummAli,
        lines: [OrderLine(itemID: UUID(), name: "Machboos tray", symbol: "fork.knife", quantity: 2, listPrice: 6, unitPrice: 4.8),
                OrderLine(itemID: UUID(), name: "Luqaimat (12 pcs)", quantity: 1, listPrice: 1.5)],
        offer: SampleData.machboos, slot: nil,
        fulfilment: .delivery, deliveryAddress: "Flat 12, Building 345, Road 4012, Muharraq",
        deliveryFee: 1, payment: .benefitPay)
    store.reject(orderID: order.id, reason: "Out of rice today.")
    return NavigationStack {
        OrderStatusView(orderID: order.id)
    }
    .environment(store)
    .environment(AppRouter())
}
