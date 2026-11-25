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
    case slotFull
    case pickupUnavailable

    var errorDescription: String? {
        switch self {
        case .slotFull: "Time slot unavailable"
        case .pickupUnavailable: "Pickup unavailable"
        }
    }

    var recoverySuggestion: String? {
        switch self {
        case .slotFull: "This pickup time just filled up. Please choose another time."
        case .pickupUnavailable: "This business isn't taking pickup orders right now."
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
        SampleData.pickupSlots(for: business, now: now).map { slot in
            var slot = slot
            if fullSlots[business.id]?.contains(slot.time) == true { slot.isFull = true }
            return slot
        }
    }

    // MARK: Actions

    /// Places a pickup order (screen 3.1 -> 3.3). Throws if the slot filled up (screen 3.2).
    @discardableResult
    func placeOrder(offer: Offer, quantity: Int, slot: PickupSlot, voucher: Voucher?) throws -> PickupOrder {
        guard offer.pickupAvailable else { throw PlaceOrderError.pickupUnavailable }
        // Re-check the slot at the moment of placing: it may have filled up meanwhile.
        let current = slots(for: offer.business).first { $0.time == slot.time }
        guard let current, !current.isFull else { throw PlaceOrderError.slotFull }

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

    /// Called by the seller (F09, screens 9.2 and 9.4).
    func updateStatus(orderID: UUID, to status: OrderStatus) {
        guard let index = orders.firstIndex(where: { $0.id == orderID }) else { return }
        orders[index].status = status
    }

    /// Called by the seller with a reason (F09, screen 9.3). Nothing is charged
    /// and the voucher returns to the wallet (screen 3.6).
    func reject(orderID: UUID, reason: String) {
        guard let index = orders.firstIndex(where: { $0.id == orderID }) else { return }
        orders[index].status = .rejected
        orders[index].rejectionReason = reason
        returnVoucher(at: index)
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
