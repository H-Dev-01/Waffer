//
//  OrderStore.swift
//  Waffer
//
//  F03 – Customer Pickup Order Placement and Status
//  Developer: Husain Jaafar (202303186)
//
//  Keeps the customer's pickup orders and voucher wallet in memory.
//  When F09 (merchant order queue – Abbas Naser) is merged, the seller's
//  accept / ready / collected / reject actions call `updateStatus` / `reject`.
//

import Foundation
import Observation

enum PlaceOrderError: LocalizedError, Equatable {
    /// The slot filled up while the customer was on Review Order (screen 3.2).
    case slotFull
    /// The slot's time has passed, or it's no longer offered (not the same as full).
    case slotExpired
    case pickupUnavailable
    /// The offer ended while the customer was on Review Order.
    case offerExpired
    /// The voucher is no longer in the wallet (already used or returned elsewhere).
    case voucherUnavailable

    var errorDescription: String? {
        switch self {
        case .slotFull: "Time slot unavailable"
        case .slotExpired: "Pickup time passed"
        case .pickupUnavailable: "Pickup unavailable"
        case .offerExpired: "Offer ended"
        case .voucherUnavailable: "Voucher unavailable"
        }
    }

    var recoverySuggestion: String? {
        switch self {
        case .slotFull: "This pickup time just filled up. Please choose another time."
        case .slotExpired: "This pickup time is no longer available. Please choose another time."
        case .pickupUnavailable: "This business isn't taking pickup orders right now."
        case .offerExpired: "This offer has ended, so it can't be ordered any more."
        case .voucherUnavailable: "This voucher is no longer in your wallet. Remove it or choose another one."
        }
    }
}

@Observable
final class OrderStore {
    private(set) var orders: [PickupOrder] = []
    private(set) var vouchers: [Voucher]
    /// Slots that are full, keyed by business.
    private var fullSlots: [UUID: Set<Date>] = [:]

    init(vouchers: [Voucher] = SampleData.vouchers, includeSampleHistory: Bool = true) {
        self.vouchers = vouchers
        if includeSampleHistory { addSampleHistory() }
    }

    // MARK: Queries

    var activeOrders: [PickupOrder] {
        orders.filter { $0.status.isActive }.sorted { $0.pickupTime < $1.pickupTime }
    }

    var pastOrders: [PickupOrder] {
        orders.filter { !$0.status.isActive }.sorted { $0.placedAt > $1.placedAt }
    }

    func order(id: UUID) -> PickupOrder? { orders.first { $0.id == id } }

    func slots(for business: Business, now: Date = .now) -> [PickupSlot] {
        Self.upcomingSlotTimes(now: now).enumerated().map { index, time in
            // The 4th slot is full in the demo, to show the "Time slot unavailable" state (screen 3.2).
            let isFull = index == 3 || fullSlots[business.id]?.contains(time) == true
            return PickupSlot(time: time, isFull: isFull)
        }
    }

    /// Slots for one offer: only times before the offer ends can be picked.
    func slots(for offer: Offer, now: Date = .now) -> [PickupSlot] {
        slots(for: offer.business, now: now).filter { $0.time < offer.endsAt }
    }

    /// Four slots, 30 minutes apart, from the next whole hour. Normally read from the
    /// seller's pickup settings (F09 – screen 9.5). The list moves forward when the hour
    /// changes: at 6:55 it is 7:00–8:30, at 7:01 it is 8:00–9:30. `bookableSlot(_:for:now:)`
    /// therefore also accepts a slot from the previous hour's list while it is still ahead.
    static func upcomingSlotTimes(now: Date = .now, calendar: Calendar = .current) -> [Date] {
        let start = calendar.dateInterval(of: .hour, for: now)?.end ?? now.addingTimeInterval(3600)
        return (0..<4).map { start.addingTimeInterval(Double($0) * 30 * 60) }
    }

    /// The slot as it stands now, or nil when it can no longer be booked: its time has
    /// passed, it falls at or after the offer's end, or it isn't in the current list or
    /// the previous hour's list. A slot picked at 6:55 for 7:30 is still bookable at 7:01,
    /// even though the list has moved on to 8:00–9:30 (re-review fix).
    func bookableSlot(_ slot: PickupSlot, for offer: Offer, now: Date = .now) -> PickupSlot? {
        guard slot.time > now, slot.time < offer.endsAt else { return nil }
        let matches = [now, now.addingTimeInterval(-3600)].compactMap { window in
            slots(for: offer, now: window).first { $0.time == slot.time }
        }
        guard var match = matches.first else { return nil }
        // Full in either list means full: a slot doesn't free up because the hour changed.
        match.isFull = matches.contains { $0.isFull }
        return match
    }

    // MARK: Actions

    /// Places a pickup order (screen 3.1 -> 3.3). Throws if the slot filled up (screen 3.2),
    /// the slot's time has passed, the offer ended or the voucher left the wallet.
    @discardableResult
    func placeOrder(offer: Offer, quantity: Int, slot: PickupSlot, voucher: Voucher?,
                    now: Date = .now) throws -> PickupOrder {
        guard offer.pickupAvailable else { throw PlaceOrderError.pickupUnavailable }
        guard !offer.isExpired(at: now) else { throw PlaceOrderError.offerExpired }
        // Re-check the slot at the moment of placing. A slot that is no longer offered
        // (its time passed, or it falls after the offer ends) is expired, not full.
        guard let current = bookableSlot(slot, for: offer, now: now) else {
            throw PlaceOrderError.slotExpired
        }
        guard !current.isFull else { throw PlaceOrderError.slotFull }
        // The store checks the wallet itself, so callers (F04, F09) can't reuse a voucher.
        if let voucher, !vouchers.contains(where: { $0.id == voucher.id }) {
            throw PlaceOrderError.voucherUnavailable
        }

        let order = PickupOrder(
            id: UUID(),
            number: nextOrderNumber(),
            pickupCode: String(format: "%04d", Int.random(in: 0...9999)),
            offer: offer,
            quantity: quantity,
            pickupTime: slot.time,
            voucher: voucher,
            price: PriceSummary(offer: offer, quantity: quantity, voucher: voucher),
            placedAt: .now,
            status: .placed)

        if let voucher { vouchers.removeAll { $0.id == voucher.id } }
        orders.insert(order, at: 0)
        return order
    }

    /// Customer cancels before the seller accepts. The voucher goes back to the wallet.
    func cancel(orderID: UUID) {
        guard let index = orders.firstIndex(where: { $0.id == orderID }),
              orders[index].canCancel else { return }
        orders[index].status = .cancelled
        returnVoucher(at: index)
    }

    /// Called by the seller (F09, screens 9.2 and 9.4). Only allowed steps are applied:
    /// Placed → Accepted → Ready → Collected. Returns false when the change isn't allowed,
    /// for example a collected order can't be changed again.
    @discardableResult
    func updateStatus(orderID: UUID, to status: OrderStatus) -> Bool {
        guard let index = orders.firstIndex(where: { $0.id == orderID }),
              orders[index].status.canChange(to: status) else { return false }
        if status == .rejected || status == .cancelled { returnVoucher(at: index) }
        orders[index].status = status
        return true
    }

    /// Called by the seller with a reason (F09, screen 9.3). Nothing is charged
    /// and the voucher returns to the wallet (screen 3.6). Only a placed or accepted
    /// order can be rejected.
    @discardableResult
    func reject(orderID: UUID, reason: String) -> Bool {
        guard let index = orders.firstIndex(where: { $0.id == orderID }),
              orders[index].status.canChange(to: .rejected) else { return false }
        orders[index].status = .rejected
        orders[index].rejectionReason = reason
        returnVoucher(at: index)
        return true
    }

    /// Lets the demo mark a slot as full so screen 3.2 can be tested.
    func markSlotFull(_ slot: PickupSlot, business: Business) {
        fullSlots[business.id, default: []].insert(slot.time)
    }

    private var lastOrderNumber = 1041

    private func nextOrderNumber() -> String {
        lastOrderNumber += 1
        return "W-\(lastOrderNumber)"
    }

    private func returnVoucher(at index: Int) {
        guard let voucher = orders[index].voucher, !orders[index].voucherReturned else { return }
        vouchers.append(voucher)
        orders[index].voucherReturned = true
    }

    // MARK: Demo data

    private func addSampleHistory() {
        let yesterday = Date.now.addingTimeInterval(-86_400)
        let collected = PickupOrder(
            id: UUID(), number: "W-1031", pickupCode: "5521",
            offer: SampleData.bakhoor, quantity: 1,
            pickupTime: yesterday, voucher: nil,
            price: PriceSummary(offer: SampleData.bakhoor, quantity: 1, voucher: nil),
            placedAt: yesterday.addingTimeInterval(-3600), status: .collected)

        let rejectedVoucher = Voucher(title: "BD 0.500 off a mathrooba pot", amount: 0.500)
        let rejected = PickupOrder(
            id: UUID(), number: "W-1027", pickupCode: "0817",
            offer: SampleData.mathrooba, quantity: 1,
            pickupTime: yesterday.addingTimeInterval(-86_400), voucher: rejectedVoucher,
            price: PriceSummary(offer: SampleData.mathrooba, quantity: 1, voucher: rejectedVoucher),
            placedAt: yesterday.addingTimeInterval(-90_000), status: .rejected,
            rejectionReason: "Mathrooba is sold out for today.",
            voucherReturned: true)

        orders = [collected, rejected]
    }
}
