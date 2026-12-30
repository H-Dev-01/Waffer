//
//  CheckoutView.swift
//  Waffer
//
//  F11 – Checkout (BenefitPay / Cash), BenefitPay confirmation, Order confirmed
//  and Order placed (cash)
//  Figma: Checkout, CheckoutCash, Overlay/BenefitPay confirm, OrderConfirmed, OrderPlacedCash
//  Developer: Hussain Mohammed (202402183)
//

import SwiftUI

struct CheckoutView: View {
    @Environment(BasketStore.self) private var basket
    @Environment(OrderStore.self) private var orders
    @Environment(AppRouter.self) private var router
    @Environment(DiscoveryStore.self) private var discovery
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    @State private var fulfilment: Fulfilment = .pickup
    @State private var slots: [PickupSlot] = []
    @State private var selectedSlot: PickupSlot?
    @State private var payment: PaymentMethod = .benefitPay
    @State private var deliveryAddress = ""
    /// Set when BenefitPay opens; carries the order number the sheet shows.
    @State private var pendingPayment: PendingPayment?
    @State private var errorMessage: String?

    private var business: Business? { basket.business }
    private var canDeliver: Bool { business?.fulfilment.contains(.delivery) ?? false }
    private var fee: Double { fulfilment == .delivery ? BasketStore.deliveryFee : 0 }
    private var totalToPay: Double { basket.total + fee }

    private var trimmedAddress: String { deliveryAddress.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var addressIsValid: Bool { trimmedAddress.count >= 6 }

    private var canPlace: Bool {
        guard !basket.isEmpty else { return false }
        if fulfilment == .delivery { return addressIsValid }
        return selectedSlot != nil
    }

    /// F11 uses the app's pickup/delivery choice; F03's order API has its own type.
    private var orderFulfilment: OrderFulfilment { fulfilment == .delivery ? .delivery : .pickup }

    /// "1 item", "3 items".
    private var itemsText: String { BasketStore.itemCountText(basket.itemCount) }

    var body: some View {
        Group {
            if let business {
                content(business)
            } else {
                ContentUnavailableView("Your basket is empty", systemImage: "basket",
                                       description: Text("Add items from a home business to check out."))
            }
        }
        .wafferScreen("Checkout")
        .onAppear(perform: loadSlots)
        .sheet(item: $pendingPayment) { payment in
            BenefitPaySheet(amount: totalToPay, businessName: business?.name ?? "",
                            orderLine: "#\(payment.orderNumber) · \(itemsText)",
                            pickupLine: whenText, isStillAvailable: { problemBeforePaying() == nil },
                            onApproved: { place(paid: true) },
                            onUnavailable: { errorMessage = problemBeforePaying() ?? Self.slotGoneMessage })
        }
        .alert("Couldn't place your order", isPresented: Binding(get: { errorMessage != nil },
                                                                set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) { loadSlots() }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func content(_ business: Business) -> some View {
        ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    // Basket summary
                    AdaptiveStack(spacing: 12) { isStacked in
                        HStack(spacing: -10) {
                            ForEach(basket.lines.prefix(3)) { line in
                                ArtworkView(symbol: line.item.symbol, photoID: line.item.id, cornerRadius: 10)
                                    .frame(width: 40, height: 40)
                                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(WafferTheme.card, lineWidth: 2))
                            }
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(business.name).font(.subheadline.weight(.semibold))
                            Text("\(itemsText) · \(basket.total.bd)").font(.caption).foregroundStyle(WafferTheme.muted)
                        }
                        if !isStacked { Spacer() }
                        Button("Edit") { dismiss() }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(WafferTheme.red)
                            .accessibilityLabel("Edit basket")
                    }
                    .wafferCard(padding: 12)

                    // Pickup or delivery
                    Text("How do you want it?").sectionLabel()
                    // One under the other at the largest text sizes, so "Delivery" doesn't break.
                    AdaptiveStack(spacing: 4) { _ in
                        segment(AppText.string("Pickup"), value: .pickup, enabled: true)
                        segment(canDeliver ? AppText.string("Delivery · \(BasketStore.deliveryFee.bd)") : AppText.string("Delivery · not offered"),
                                value: .delivery, enabled: canDeliver)
                    }
                    .padding(4)
                    .background(WafferTheme.beige, in: .rect(cornerRadius: 14))

                    if fulfilment == .pickup {
                        // The full address, with Directions under it at large text sizes.
                        let addressLayout = typeSize.isAccessibilitySize
                            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
                            : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
                        addressLayout {
                            Label(business.address, systemImage: "mappin.and.ellipse")
                                .font(.caption)
                                .foregroundStyle(WafferTheme.muted)
                                .fixedSize(horizontal: false, vertical: true)
                            if !typeSize.isAccessibilitySize { Spacer() }
                            Button("Directions") { openDirections(to: business) }
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(WafferTheme.red)
                        }

                        Text(pickupHeading)
                            .sectionLabel()
                        if slots.isEmpty {
                            Text("\(business.name) isn't taking pickup orders right now.")
                                .font(.subheadline).foregroundStyle(WafferTheme.muted)
                        } else {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(slots) { slot in
                                        slotChip(slot)
                                    }
                                }
                            }
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Deliver to").font(.subheadline.weight(.semibold))
                                .accessibilityHidden(true)   // read as the field's name (below)
                            TextField("House, road and block", text: $deliveryAddress, axis: .vertical)
                                .textContentType(.fullStreetAddress)
                                .accessibilityLabel("Deliver to: house, road and block")
                                .padding(14)
                                .background(WafferTheme.beige, in: .rect(cornerRadius: 12))
                            Text(basket.noticeDays > 0
                                 ? "Delivered tomorrow by \(business.name), because an offer in your basket is ordered a day ahead."
                                 : "Delivered today by \(business.name), usually within an hour of being ready.")
                                .font(.caption).foregroundStyle(WafferTheme.muted)
                        }
                    }

                    // Payment method
                    Text("Payment method").sectionLabel()
                    paymentOption(.benefitPay, title: "BenefitPay", subtitle: "Pay now from your bank app",
                                  symbol: "iphone.gen3.radiowaves.left.and.right")
                    paymentOption(.cash, title: "Cash",
                                  subtitle: fulfilment == .pickup ? "Pay when you collect your order" : "Pay the driver on delivery",
                                  symbol: "banknote")

                    BasketTotals(subtotal: basket.subtotal, itemCount: basket.itemCount,
                                 offerLabel: basket.offerLabel, offerDiscount: basket.offerDiscount,
                                 fee: fulfilment == .pickup ? (label: "Pickup", amount: 0.0) : (label: "Delivery", amount: fee),
                                 totalLabel: payment == .cash ? (fulfilment == .pickup ? "Pay at pickup" : "Pay on delivery")
                                                              : "Total to pay",
                                 total: totalToPay)

                    // At large text sizes the note moves here, so the bottom bar stays small.
                    if typeSize.isAccessibilitySize { paymentNote }
                }
                .padding(16)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 6) {
                    Button(payment == .benefitPay ? "Pay \(totalToPay.bd) with BenefitPay"
                                                  : "Place order · Pay \(totalToPay.bd) in cash",
                           action: checkout)
                        .buttonStyle(.wafferPrimary)
                        .disabled(!canPlace)
                    if !typeSize.isAccessibilitySize { paymentNote }
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 6)
                .background(.bar)
            }
        }

        // MARK: Pieces

        @ViewBuilder private var paymentNote: some View {
            if payment == .benefitPay {
                Label("You'll approve the payment in BenefitPay", systemImage: "lock.fill")
                    .font(.caption).foregroundStyle(WafferTheme.muted)
            } else {
                Text("Have the exact amount ready if you can.")
                    .font(.caption).foregroundStyle(WafferTheme.muted)
            }
        }

        private func segment(_ title: String, value: Fulfilment, enabled: Bool) -> some View {
            Button {
                withAnimation(.snappy) { fulfilment = value }
            } label: {
                Text(title)
                    .font(.subheadline.weight(fulfilment == value ? .semibold : .regular))
                    .foregroundStyle(fulfilment == value ? WafferTheme.ink : WafferTheme.muted)
                    .frame(maxWidth: .infinity, minHeight: 38)
                    .background(fulfilment == value ? WafferTheme.card : Color.clear, in: .rect(cornerRadius: 10))
            }
            .buttonStyle(.plain)
            .disabled(!enabled)
            .accessibilityAddTraits(fulfilment == value ? .isSelected : [])
        }

        private func slotChip(_ slot: PickupSlot) -> some View {
            let isSelected = slot == selectedSlot
            return Button {
                selectedSlot = slot
            } label: {
                Text(slot.isFull ? "\(slot.label) · Full" : slot.label)
                    .font(.subheadline.weight(isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? Color.white : slot.isFull ? WafferTheme.muted.opacity(0.7) : WafferTheme.ink)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(isSelected ? WafferTheme.red : slot.isFull ? WafferTheme.beige.opacity(0.5) : WafferTheme.beige,
                                in: .capsule)
            }
            .buttonStyle(.plain)
            .disabled(slot.isFull)
            .accessibilityLabel(slot.isFull ? "\(slot.label), full" : slot.label)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
        }

        private func paymentOption(_ method: PaymentMethod, title: String, subtitle: String, symbol: String) -> some View {
            let selected = payment == method
            return Button { payment = method } label: {
                HStack(spacing: 12) {
                    // Left out at the largest text sizes, so "BenefitPay" fits on one line.
                    if !typeSize.isAccessibilitySize {
                        Image(systemName: symbol)
                            .foregroundStyle(WafferTheme.ink)
                            .frame(width: 40, height: 40)
                            .background(selected ? WafferTheme.card : WafferTheme.beige, in: .rect(cornerRadius: 10))
                            .decorativeIcon()
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(AppText.translated(title)).font(.subheadline.weight(.semibold)).foregroundStyle(WafferTheme.ink)
                        Text(AppText.translated(subtitle)).font(.caption).foregroundStyle(WafferTheme.muted)
                    }
                    Spacer()
                    Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                        .font(.title3)
                        .foregroundStyle(selected ? WafferTheme.red : WafferTheme.muted)
                        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                        .accessibilityHidden(true)   // read as "Selected" (below)
                }
                .padding(12)
                .background(selected ? WafferTheme.redSoft : WafferTheme.card, in: .rect(cornerRadius: WafferTheme.cornerRadius))
                .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius)
                    .stroke(selected ? WafferTheme.red : WafferTheme.border, lineWidth: selected ? 1.5 : 1))
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(selected ? .isSelected : [])
        }

        /// "Today", "Tomorrow" or the weekday, for a pickup time.
        private func dayName(_ time: Date) -> String {
            if Calendar.current.isDateInToday(time) { return "Today" }
            if Calendar.current.isDateInTomorrow(time) { return "Tomorrow" }
            return time.formatted(.dateTime.weekday(.wide).locale(AppText.locale))
        }

        /// "Pickup time · tomorrow" when every time is on one day; just "Pickup time" otherwise.
        private var pickupHeading: String {
            let days = Set(slots.map { dayName($0.time) })
            guard days.count == 1, let day = days.first else { return AppText.string("Pickup time") }
            if AppText.isArabic { return AppText.string("Pickup time · \(AppText.translated(day))") }
            return "Pickup time · \(day == "Today" || day == "Tomorrow" ? day.lowercased() : day)"
        }

        private var whenText: String {
            if fulfilment == .delivery { return basket.noticeDays > 0 ? "Delivery, tomorrow" : "Delivery, today" }
            guard let selectedSlot else { return "" }
            return "\(AppText.translated(dayName(selectedSlot.time)))\(AppText.isArabic ? "،" : ",") \(selectedSlot.label)"
        }

        // MARK: Actions

        private func loadSlots() {
            guard let business else { return }
            slots = orders.slots(for: business, noticeDays: basket.noticeDays)
            if selectedSlot == nil || slots.first(where: { $0.time == selectedSlot?.time })?.isFull != false {
                selectedSlot = slots.first { !$0.isFull }
            }
        }

        static var slotGoneMessage: String {
            AppText.string("That pickup time is no longer available. Choose another time. Nothing was charged.")
        }

        private func checkout() {
            // Check everything the order needs before any payment starts, so a paid order can't fail.
            // BenefitPay checks again right before it approves.
            if let problem = problemBeforePaying() {
                errorMessage = problem
                return
            }
            if payment == .benefitPay {
                pendingPayment = PendingPayment(orderNumber: orders.previewNextOrderNumber)
            } else {
                place(paid: false)
            }
        }

        /// What would stop the order, in the customer's words; nil when it can be placed.
        private func problemBeforePaying() -> String? {
            guard let business, !basket.isEmpty else { return AppText.string("Your basket is empty.") }
            // Checked here too, so BenefitPay is never approved for an order that can't be placed.
            if !(discovery.businesses.first { $0.id == business.id } ?? business).isTakingOrders {
                return AppText.string("\(business.name) isn't taking orders right now. Nothing was charged.")
            }
            if let stock = basket.stockProblem { return stock }
            switch orderFulfilment {
            case .delivery:
                return addressIsValid ? nil : AppText.string("Add your delivery address (house, road and block).")
            case .pickup:
                // The same rule placeBasketOrder uses: the time exists, isn't full and hasn't passed.
                guard let selectedSlot, orders.bookableSlot(selectedSlot, for: business,
                                          noticeDays: basket.noticeDays) != nil else {
                    return Self.slotGoneMessage
                }
                return nil
            }
        }

        private func place(paid: Bool) {
            guard let business else { return }
            if let problem = problemBeforePaying() {
                errorMessage = problem
                return
            }
            let firstName = UserDefaults.standard.string(forKey: ProfileKeys.firstName) ?? ""
            do {
                let order = try orders.placeBasketOrder(
                    business: business, lines: basket.orderLines, offer: basket.referenceOffer,
                    slot: orderFulfilment == .pickup ? selectedSlot : nil,
                    fulfilment: orderFulfilment,
                    deliveryAddress: orderFulfilment == .delivery ? trimmedAddress : nil,
                    deliveryFee: fee,
                    payment: paid ? .benefitPay : .cash,
                    customerName: firstName.isEmpty ? PickupOrder.defaultCustomerName : firstName,
                    noticeDays: basket.noticeDays)
                basket.clear()
                router.reset(to: [.basketOrderPlaced(order.id)])
            } catch {
                let reason = (error as? LocalizedError)?.errorDescription ?? AppText.string("Please try again.")
                // BenefitPay approval is simulated until its SDK is connected, so nothing was taken.
                errorMessage = paid ? "\(reason) " + AppText.string("Your payment wasn't taken.") : reason
            }
        }

        private func openDirections(to business: Business) {
            Directions.open(to: business)
        }
    }

    // MARK: - BenefitPay confirmation

    /// Opens the BenefitPay sheet with the order number it will get.
    struct PendingPayment: Identifiable {
        let id = UUID()
        let orderNumber: String
    }

    struct BenefitPaySheet: View {
        @Environment(\.dismiss) private var dismiss
        @Environment(\.dynamicTypeSize) private var typeSize
        let amount: Double
        let businessName: String
        let orderLine: String
        let pickupLine: String
        /// Checked before the payment starts and again right before it is approved.
        let isStillAvailable: () -> Bool
        let onApproved: () -> Void
        let onUnavailable: () -> Void

        @State private var isApproving = false

        var body: some View {
            ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    Image(systemName: "iphone.gen3.radiowaves.left.and.right")
                        .foregroundStyle(WafferTheme.red)
                        .frame(width: 44, height: 44)
                        .background(WafferTheme.redSoft, in: .rect(cornerRadius: 12))
                        .decorativeIcon()
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Confirm payment").font(.headline)
                            .accessibilityAddTraits(.isHeader)
                        Text("Approve this payment in your BenefitPay app").font(.subheadline).foregroundStyle(WafferTheme.muted)
                    }
                }
                VStack(spacing: 6) {
                    Text("Amount to pay").font(.subheadline).foregroundStyle(WafferTheme.muted)
                    Text(amount.bd).wafferNumberFont(34)
                        .lineLimit(1).minimumScaleFactor(0.5)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
                .wafferCard(padding: 18)

                VStack(spacing: 8) {
                    DetailRow(label: "Pay to", value: businessName)
                    DetailRow(label: "Order", value: orderLine)
                    DetailRow(label: pickupLine.hasPrefix("Delivery") ? "Delivery" : "Pickup",
                              value: pickupLine.replacingOccurrences(of: "Delivery, ", with: "").capitalizedFirst)
                    DetailRow(label: "Method", value: "BenefitPay")
                }
                .font(.subheadline)
                .wafferCard()

                Button {
                    approve()
                } label: {
                    if isApproving {
                        HStack(spacing: 8) { ProgressView().tint(.white); Text("Waiting for approval…") }
                    } else {
                        Text("Open BenefitPay")
                    }
                }
                .buttonStyle(.wafferPrimary)
                .disabled(isApproving)
                Button("Cancel") { dismiss() }
                    .buttonStyle(.wafferSecondary)
                    .disabled(isApproving)
                Text("Your order goes to the kitchen as soon as the payment is approved. Nothing is charged if you cancel.")
                    .font(.caption)
                    .foregroundStyle(WafferTheme.muted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }
            .padding(20)
        }
        // Scrolls and opens full height at large text sizes, so the buttons are never cut off.
        .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.height(560), .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(WafferTheme.cream)
        .interactiveDismissDisabled(isApproving)
        .announces(isApproving ? "Waiting for approval" : nil)
    }

    /// Until BenefitPay's merchant SDK is connected, approval is simulated after a short wait.
    private func approve() {
        guard isStillAvailable() else {
            cancelUnavailable()
            return
        }
        isApproving = true
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            guard isStillAvailable() else {
                cancelUnavailable()
                return
            }
            dismiss()
            try? await Task.sleep(for: .milliseconds(350))
            onApproved()
        }
    }

    /// The pickup time went while the sheet was open: nothing is approved or charged.
    private func cancelUnavailable() {
        dismiss()
        Task {
            try? await Task.sleep(for: .milliseconds(350))
            onUnavailable()
        }
    }
}

private extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}

// MARK: - Order confirmed (BenefitPay) / Order placed (cash)

struct BasketOrderPlacedView: View {
    @Environment(OrderStore.self) private var store
    @Environment(AppRouter.self) private var router
    @Environment(\.horizontalSizeClass) private var sizeClass
    let orderID: UUID
    @State private var celebrate = false

    var body: some View {
        ScrollView {
            if let order = store.order(id: orderID) {
                VStack(spacing: 20) {
                    VStack(spacing: 12) {
                        Image(systemName: "checkmark")
                            .wafferNumberFont(30, weight: .semibold)
                            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)   // stays inside its 72 pt circle
                            .foregroundStyle(.white)
                            .frame(width: 72, height: 72)
                            .background(WafferTheme.red, in: .circle)
                            .accessibilityHidden(true)
                        Text(order.isPaid ? "Order confirmed" : "Order placed").wafferHeadlineFont()
                            .multilineTextAlignment(.center)
                            .accessibilityAddTraits(.isHeader)
                        Text(order.isPaid
                             ? "Payment received. Order #\(order.number) was sent to \(order.business.name). We'll tell you when it's ready."
                             : "Order #\(order.number) was sent to \(order.business.name). We'll tell you when they accept it.")
                            .font(.subheadline)
                            .foregroundStyle(WafferTheme.muted)
                            .multilineTextAlignment(.center)
                    }

                    VStack(spacing: 8) {
                        Text(order.fulfilment == .pickup ? "Your pickup code" : "Your delivery code")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(WafferTheme.goldDark)   // gold on goldSoft is hard to read
                        Text(order.pickupCode.map(String.init).joined(separator: " "))
                            .wafferNumberFont(40)
                            .lineLimit(1).minimumScaleFactor(0.5)
                            .accessibilityLabel("Code \(order.pickupCode.map(String.init).joined(separator: " "))")
                        Text(order.fulfilment == .pickup ? "Show this code when you collect" : "Give this code to the driver")
                            .font(.caption).foregroundStyle(WafferTheme.ink.opacity(0.7))
                    }
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 22)
                    .background(WafferTheme.goldSoft, in: .rect(cornerRadius: WafferTheme.cornerRadius))
                    .accessibilityElement(children: .combine)

                    VStack(spacing: 10) {
                        DetailRow(label: "Status", value: order.isPaid ? "Paid" : order.status.rawValue,
                                  valueColor: order.isPaid ? WafferTheme.green : order.status.badgeForeground)
                        DetailRow(label: order.fulfilment == .pickup ? "Pickup" : "Delivery",
                                  value: order.fulfilment == .delivery && Calendar.current.isDateInToday(order.pickupTime)
                                      ? "Today" : order.friendlyPickupTime)
                        if order.isPaid {
                            DetailRow(label: "Paid with", value: "BenefitPay · \(order.price.total.bd)")
                        } else {
                            DetailRow(label: order.fulfilment == .pickup ? "Pay in cash at pickup" : "Pay in cash on delivery",
                                      value: order.price.total.bd)
                        }
                        DetailRow(label: order.pointsLabel, value: "+\(order.price.points)", valueColor: WafferTheme.green)
                    }
                    .font(.subheadline)
                    .wafferCard()

                    VStack(spacing: 12) {
                        Button("Track order") { router.reset(to: [.myOrders, .orderStatus(order.id)]) }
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
}
