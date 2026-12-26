//
//  MerchantOrderDetailView.swift
//  Waffer
//
//  F09 – Screens 9.2 Order Detail, 9.3 Reject Reason and 9.4 Handover
//  The screen changes with the order's status: Placed → Accept / Reject;
//  Accepted → Mark ready; Ready → pickup code and Confirm collected.
//  Every change shows on the customer's Order Status screen (3.5).
//  Figma: MerchantOrderDetail_, Overlay/Reject reason_, OrderHandover_Abbas_202300580
//  Developer: Abbas Naser (202300580) · Tester: Ali Khalifa (202303526)
//

import SwiftUI

struct MerchantOrderDetailView: View {
    @Environment(OrderStore.self) private var orders
    @Environment(RewardsStore.self) private var rewards
    @Environment(CampaignStore.self) private var campaigns

    let orderID: UUID

    @State private var showingReject = false
    @State private var code = ""
    @State private var codeError: String?
    @State private var confirmation: String?
    /// Shown when the order changed before the seller's tap (for example the customer cancelled).
    @State private var problem: String?
    @FocusState private var codeFocused: Bool

    var body: some View {
        Group {
            if let order = orders.order(id: orderID) {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 14) {
                            StatusTimeline(status: order.status)                 // 2 (shared with F03)
                                // Ali's test on #75: at accessibility sizes the tick grew out of its 24 pt circle.
                                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                            amountCard(order)                                     // 3
                            customerCard(order)                                   // 4
                            actions(order)                                        // 5–6 / 9.4
                            if let problem { ErrorText(problem) }
                            if let confirmation {                                 // 9.4, element 5
                                Label(confirmation, systemImage: "checkmark.circle.fill")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(WafferTheme.green)
                                    .padding(14)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(WafferTheme.greenSoft, in: .rect(cornerRadius: 12))
                                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                            }
                        }
                        .padding(16)
                    }
                    .scrollDismissesKeyboard(.interactively)
                    // Ali's tests on #75: the number pad and its Done bar could cover "Confirm
                    // collected" (9.4). The code is always 4 digits, so the pad closes by itself
                    // after the 4th one and the button is free to tap.
                    .onChange(of: codeFocused) { _, focused in
                        if focused { scrollToConfirm(proxy) }
                    }
                    .onChange(of: code) { _, newValue in
                        guard newValue.count == 4 else { return }
                        codeFocused = false
                        scrollToConfirm(proxy)
                    }
                }
                .toolbar {
                    ToolbarItemGroup(placement: .keyboard) {
                        Spacer()
                        Button("Done") { codeFocused = false }
                    }
                }
                .foregroundStyle(WafferTheme.ink)   // readable in dark mode too
                .wafferScreen("Order #\(order.number)")
                .sheet(isPresented: $showingReject) {
                    RejectReasonSheet(order: order) { reason in
                        guard orders.reject(orderID: order.id, reason: reason) else { return fail(order) }
                        announce("Order rejected · the customer sees your reason in their order")
                    }
                }
                .animation(.default, value: order.status)
            } else {
                ContentUnavailableView("Order not found", systemImage: "bag").foregroundStyle(WafferTheme.ink).wafferScreen("Order")
            }
        }
    }

    // MARK: 3 Items and amount

    private func amountCard(_ order: PickupOrder) -> some View {
        VStack(spacing: 10) {
            DetailRow(label: order.itemLine, value: order.price.subtotal.bd)
            if order.price.offerDiscount > 0 {
                DetailRow(label: "Offer · \(order.offer.discountPercent)% off",
                          value: "− " + order.price.offerDiscount.bd, valueColor: WafferTheme.green)
            }
            if let voucher = order.voucher {
                DetailRow(label: "Voucher · \(voucher.code)",
                          value: "− " + order.price.voucherDiscount.bd, valueColor: WafferTheme.green)
            }
            Divider()
            // BenefitPay orders are already paid, and delivery orders are paid at the customer's door.
            DetailRow(label: order.isPaid ? "Paid with BenefitPay"
                                          : order.isDelivery ? "Collect on delivery" : "Collect at the door",
                      value: order.price.total.bd, bold: true)
        }
        .wafferCard()
    }

    // MARK: 4 Customer and time

    private func customerCard(_ order: PickupOrder) -> some View {
        VStack(spacing: 10) {
            DetailRow(label: "Customer", value: order.customerName)
            DetailRow(label: "Pickup", value: order.friendlyPickupTime)
            if order.status.isActive {
                // Counts up while the screen is open, like the queue.
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    let minutes = max(0, Int(context.date.timeIntervalSince(order.placedAt) / 60))
                    DetailRow(label: "Waiting", value: WaitingTime.text(minutes), valueColor: WafferTheme.gold)
                }
            }
            if let reason = order.rejectionReason, order.status == .rejected {
                DetailRow(label: "Reason", value: reason, valueColor: WafferTheme.red)
            }
        }
        .wafferCard()
    }

    // MARK: Actions by status

    @ViewBuilder
    private func actions(_ order: PickupOrder) -> some View {
        switch order.status {
        case .placed:
            HStack(spacing: 12) {
                Button("Reject") { showingReject = true }                    // 5
                    .font(.body.weight(.semibold))
                    .foregroundStyle(WafferTheme.ink)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(WafferTheme.card, in: .rect(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(WafferTheme.border))
                Button("Accept") {                                           // 6
                    guard orders.updateStatus(orderID: order.id, to: .accepted) else { return fail(order) }
                    announce("Accepted at \(Date.now.formatted(date: .omitted, time: .shortened)) · the customer sees it in their order")
                }
                .buttonStyle(.wafferPrimary)
            }
            Text("Accepting shows the customer you'll have it ready at \(order.pickupTime.formatted(date: .omitted, time: .shortened)).")
                .font(.caption).foregroundStyle(WafferTheme.muted)

        case .accepted:
            Button("Mark ready for pickup") {
                guard orders.updateStatus(orderID: order.id, to: .ready) else { return fail(order) }
                announce("Marked ready at \(Date.now.formatted(date: .omitted, time: .shortened)) · the customer sees it in their order")
            }
            .buttonStyle(.wafferPrimary)
            Text("The customer's order screen will show it's ready to collect.")
                .font(.caption).foregroundStyle(WafferTheme.muted)

        case .ready:
            handover(order)

        case .collected:
            Label("Collected · \(order.price.points) points added to the customer", systemImage: "hand.thumbsup.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(WafferTheme.green)
        case .rejected, .cancelled:
            Text(order.status == .cancelled ? "The customer cancelled this order." : "You rejected this order. Any voucher went back to the customer.")
                .font(.subheadline).foregroundStyle(WafferTheme.muted)
        }
    }

    // MARK: 9.4 Handover

    @ViewBuilder
    private func handover(_ order: PickupOrder) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Customer pickup code").font(.subheadline.weight(.semibold))       // 3
            TextField("4-digit code", text: $code)
                .keyboardType(.numberPad)   // no .oneTimeCode: the code comes from the customer, not the seller's SMS
                .font(.system(.title2, design: .monospaced).weight(.semibold))
                .kerning(8)
                .focused($codeFocused)
                .padding(.horizontal, 14)
                .frame(height: 56)
                .background(WafferTheme.card, in: .rect(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12)
                    .stroke(codeError != nil ? WafferTheme.red : (codeFocused ? WafferTheme.red : WafferTheme.border),
                            lineWidth: codeFocused || codeError != nil ? 1.5 : 1))
                .onChange(of: code) { _, newValue in
                    // Arabic-Indic digits (٨٦٠٣) become 8603, so a correct code typed on an Arabic
                    // keyboard still matches (Ali's re-test on #75).
                    let digits = String(newValue.compactMap(\.wholeNumberValue).map(String.init).joined().prefix(4))
                    if digits != newValue { code = digits }
                    codeError = nil
                }
            if let codeError {
                ErrorText(codeError)
            } else {
                Text("Ask for the 4-digit code on the customer's order screen.")
                    .font(.caption).foregroundStyle(WafferTheme.muted)
            }
            // Option B (#106): the voucher is applied at collection, so the seller sees it here.
            if let voucher = order.voucher {
                Label("Voucher \(voucher.code) · − \(order.price.voucherDiscount.bd) is already off the total",
                      systemImage: "ticket")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(WafferTheme.green)
                    .padding(.top, 4)
            }
        }
        Button("Confirm collected") { confirmCollected(order) }                     // 4
            .buttonStyle(.wafferPrimary)
            .disabled(code.count != 4)
            .id(Self.confirmID)
    }

    private static let confirmID = "confirm-collected"

    private func scrollToConfirm(_ proxy: ScrollViewProxy) {
        withAnimation { proxy.scrollTo(Self.confirmID, anchor: .center) }
    }

    private func confirmCollected(_ order: PickupOrder) {
        guard code == order.pickupCode else {
            codeError = "That code doesn't match this order. Check it with the customer."
            return
        }
        codeFocused = false
        // Points and the used reward only count if the order really moved to Collected
        // (review on #75: updateStatus refuses, for example, an order that was cancelled).
        guard orders.updateStatus(orderID: order.id, to: .collected) else { return fail(order) }
        // 9.4: a voucher from a campaign counts as used (10.3).
        if let campaignID = order.voucher?.campaignID {
            campaigns.recordRewardUsed(campaignID: campaignID)
        }
        code = ""
        if Backend.isLive {
            // BE-5: the points belong to the customer, so their own phone adds them when it
            // sees the order turn Collected (RewardsStore), not this seller's phone. The
            // Collected row above already says so, so no second message here.
            withAnimation { problem = nil; confirmation = nil }
        } else {
            // Demo mode has one phone for both sides, so add them here (Gold gets 1.5×).
            let added = rewards.addPoints(order.price.points, reason: "Pickup \(order.number) · \(order.business.name)")
            announce("Collected · \(added) points added for \(order.customerName)")
        }
    }

    private func announce(_ message: String) {
        withAnimation { problem = nil; confirmation = message }
    }

    /// The status change was refused: say so instead of a confirmation.
    private func fail(_ order: PickupOrder) {
        let now = orders.order(id: order.id)?.status ?? order.status
        withAnimation {
            confirmation = nil
            problem = "This order can't be changed any more. It's now \(now.rawValue.lowercased())."
        }
    }
}

// MARK: - 9.3 Reject Reason

struct RejectReasonSheet: View {
    @Environment(\.dismiss) private var dismiss
    let order: PickupOrder
    let onReject: (String) -> Void

    @State private var choice: String?
    @State private var otherText = ""

    private var reasons: [String] {
        ["Sold out for today", "Kitchen closing early",
         "Can't make it by \(order.pickupTime.formatted(date: .omitted, time: .shortened))", "Other"]
    }

    private var finalReason: String? {
        guard let choice else { return nil }
        if choice == "Other" {
            let trimmed = otherText.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        return choice
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // 1 Title and message
                Text("Reject order #\(order.number)?").font(.title3.weight(.bold))
                Text("The customer sees your reason. Any voucher they used goes back to their wallet.")
                    .font(.subheadline).foregroundStyle(WafferTheme.muted)

                // 2 Reasons
                VStack(spacing: 0) {
                    ForEach(Array(reasons.enumerated()), id: \.element) { index, reason in
                        Button { choice = reason } label: {
                            HStack {
                                Text(reason)
                                    .font(.subheadline.weight(choice == reason ? .semibold : .regular))
                                    .foregroundStyle(WafferTheme.ink)
                                Spacer()
                                ZStack {
                                    Circle().stroke(choice == reason ? WafferTheme.red : WafferTheme.muted.opacity(0.5), lineWidth: 1.5)
                                    if choice == reason { Circle().fill(WafferTheme.red).padding(5) }
                                }
                                .frame(width: 22, height: 22)
                            }
                            .padding(14)
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(choice == reason ? .isSelected : [])
                        if index < reasons.count - 1 { Divider() }
                    }
                }
                .background(WafferTheme.card, in: .rect(cornerRadius: WafferTheme.cornerRadius))
                .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius).stroke(WafferTheme.border))

                if choice == "Other" {
                    TextField("Tell the customer why", text: $otherText, axis: .vertical)
                        .lineLimit(2...3)
                        .padding(12)
                        .background(WafferTheme.beige, in: .rect(cornerRadius: 12))
                }

                // 3 Reject order
                Button("Reject order") {
                    guard let finalReason else { return }
                    onReject(finalReason.hasSuffix(".") ? finalReason : finalReason + ".")
                    dismiss()
                }
                .buttonStyle(.wafferPrimary)
                .disabled(finalReason == nil)

                // 4 Keep order
                Button("Keep order") { dismiss() }
                    .buttonStyle(.wafferSecondary)
            }
            .padding(20)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .foregroundStyle(WafferTheme.ink)   // readable in dark mode too
        .presentationBackground(WafferTheme.cream)
    }
}
