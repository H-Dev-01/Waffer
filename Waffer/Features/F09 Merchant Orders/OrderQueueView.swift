//
//  OrderQueueView.swift
//  Waffer
//
//  F09 – Screen 9.1 Order Queue (Merchant)
//  Figma: OrderQueue_Abbas_202300580
//  Developer: Abbas Naser (202300580) · Tester: Ali Khalifa (202303526)
//

import SwiftUI

struct OrderQueueView: View {
    @Environment(OrderStore.self) private var orders
    @Environment(PickupSettingsStore.self) private var settings
    @Environment(MerchantOfferStore.self) private var merchantOffers
    @Environment(MerchantRouter.self) private var router
    @Environment(\.dynamicTypeSize) private var typeSize

    enum QueueTab: String, CaseIterable {
        case new = "New", accepted = "Accepted", ready = "Ready", done = "Done"

        func contains(_ status: OrderStatus) -> Bool {
            switch self {
            case .new: status == .placed
            case .accepted: status == .accepted
            case .ready: status == .ready
            case .done: status == .collected || status == .rejected || status == .cancelled
            }
        }
    }

    @State private var tab: QueueTab = .new

    private var business: Business { merchantOffers.business }

    /// At the accessibility text sizes rows stack, so words like "Collected" aren't split.
    private var isLarge: Bool { typeSize.isAccessibilitySize }
    private var rowLayout: AnyLayout {
        isLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 12))
    }

    /// Orders still waiting to be accepted when their pickup time has passed can't be
    /// collected any more, so they're rejected with a reason the customer sees on their order
    /// screen, the slot is freed and any voucher goes back (Husain's note on #106).
    private func expireMissedOrders(_ all: [PickupOrder], now: Date = .now) {
        for order in all where order.status == .placed && order.pickupTime < now {
            orders.reject(orderID: order.id, reason: Self.missedReason)
        }
    }

    static let missedReason = "The business didn't accept this order before the pickup time, so it was cancelled."

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            let all = orders.merchantOrders(for: business)
            let shown = all.filter { tab.contains($0.status) }
                .sorted { tab == .done ? ($0.statusUpdatedAt ?? $0.pickupTime) > ($1.statusUpdatedAt ?? $1.pickupTime)
                                       : $0.placedAt < $1.placedAt }
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    rowLayout {
                        Text("Orders").wafferHeadlineFont(30)
                        if !isLarge { Spacer() }
                        Button("Settings") { router.push(.pickupSettings) }      // 1
                            .fontWeight(.semibold)
                            .foregroundStyle(WafferTheme.red)
                            .fixedSize()
                    }

                    acceptingSwitch                                              // 2

                    // 3 Status tabs
                    Picker("Status", selection: $tab) {
                        ForEach(QueueTab.allCases, id: \.self) { option in
                            let count = all.filter { option.contains($0.status) }.count
                            Text(option == .new && count > 0 ? "New (\(count))" : option.rawValue).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onAppear { expireMissedOrders(all) }
                    .onChange(of: context.date) { expireMissedOrders(all) }

                    // 4–5 Order rows with waiting time
                    if shown.isEmpty {
                        ContentUnavailableView(emptyTitle, systemImage: "tray",
                                               description: Text(emptyMessage))
                            .padding(.top, 20)
                    } else {
                        VStack(spacing: 0) {
                            ForEach(Array(shown.enumerated()), id: \.element.id) { index, order in
                                Button { router.push(.merchantOrder(order.id)) } label: {
                                    row(order, now: context.date)
                                }
                                .buttonStyle(.plain)
                                if index < shown.count - 1 { Divider() }
                            }
                        }
                        .background(WafferTheme.card, in: .rect(cornerRadius: WafferTheme.cornerRadius))
                        .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius).stroke(WafferTheme.border))
                    }

                    if tab == .new {
                        Text("New orders wait for you to accept them. Customers can cancel until you do.")
                            .font(.caption).foregroundStyle(WafferTheme.muted)
                            .frame(maxWidth: .infinity)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(16)
            }
        }
        .foregroundStyle(WafferTheme.ink)   // readable in dark mode too
        .background(WafferTheme.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .animation(.snappy, value: tab)
        .animation(.default, value: orders.orders)
        // BE-5: follow this business's orders live while the queue is open, so a new
        // order shows up without refreshing. It does nothing in demo mode.
        .task(id: business.id) { await orders.followBusinessOrders(business.id) }
    }

    private var acceptingSwitch: some View {
        let accepting = settings.settings(for: business)?.isAcceptingOrders ?? true
        return Toggle(isOn: Binding(get: { accepting },
                                    set: { settings.setAccepting($0, for: business) })) {
            VStack(alignment: .leading, spacing: 2) {
                Text(accepting ? "Accepting pickup orders" : "Pickup orders paused")
                    .font(.subheadline.weight(.semibold))
                Text(accepting ? "Turn off to pause pickup on all your offers"
                               : "Customers can't place pickup orders until you turn this back on")
                    .font(.caption).foregroundStyle(WafferTheme.muted)
            }
        }
        .tint(WafferTheme.red)
        .wafferCard()
        .sensoryFeedback(.selection, trigger: accepting)
    }

    private func row(_ order: PickupOrder, now: Date) -> some View {
        rowLayout {
            VStack(alignment: .leading, spacing: 3) {
                Text("#\(order.number) · \(order.customerName)")
                    .font(.subheadline.weight(.bold)).foregroundStyle(WafferTheme.ink)
                Text("\(order.itemLine) · Pickup \(order.pickupTime.formatted(date: .omitted, time: .shortened))")
                    .font(.caption).foregroundStyle(WafferTheme.muted)
            }
            if !isLarge { Spacer(minLength: 8) }
            if order.status.isActive {
                let minutes = max(0, Int(now.timeIntervalSince(order.placedAt) / 60))
                Label(WaitingTime.text(minutes), systemImage: "clock")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(minutes >= 10 && order.status == .placed ? WafferTheme.red : WafferTheme.gold)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(minutes >= 10 && order.status == .placed ? WafferTheme.redSoft : WafferTheme.goldSoft,
                                in: .capsule)
                    .accessibilityLabel("Waiting \(minutes) minutes")
            } else {
                StatusBadge(status: order.status).fixedSize()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the order")
    }

    private var emptyTitle: String {
        switch tab {
        case .new: "No new orders"
        case .accepted: "Nothing being prepared"
        case .ready: "Nothing waiting for pickup"
        case .done: "No finished orders yet"
        }
    }

    private var emptyMessage: String {
        switch tab {
        case .new: "New pickup orders appear here with a waiting timer."
        case .accepted: "Orders you accept move here while you prepare them."
        case .ready: "Mark an order ready when it can be collected."
        case .done: "Collected, rejected and cancelled orders are kept here."
        }
    }
}

/// Waiting time as the queue and the order screen show it: "25 min", "1 h 25 min", "2 h".
enum WaitingTime {
    static func text(_ minutes: Int) -> String {
        guard minutes >= 60 else { return "\(minutes) min" }
        let rest = minutes % 60
        return rest == 0 ? "\(minutes / 60) h" : "\(minutes / 60) h \(rest) min"
    }
}

#Preview {
    NavigationStack { OrderQueueView() }
        .environment(OrderStore())
        .environment(PickupSettingsStore())
        .environment(MerchantOfferStore())
        .environment(MerchantRouter())
}
