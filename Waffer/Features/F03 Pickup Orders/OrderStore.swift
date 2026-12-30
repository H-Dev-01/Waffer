//
//  OrderStore.swift
//  Waffer
//
//  F03 – Customer Pickup Order Placement and Status
//  Developer: Husain Jaafar (202303186)
//
//  Keeps the customer's pickup orders and voucher wallet. In demo mode they live in
//  memory; when the app is live (BE-4) they are saved in Firestore and followed live:
//  orders/{id}, users/{uid}/vouchers and businesses/{id}/slots (see OrderRecords.swift).
//  Used by other features:
//  - F04 (Rewards – Abbas Naser) adds vouchers with `addVoucher` and marks one used
//    when a seller scans its code (`markVoucherUsed`).
//  - F09 (Merchant orders – Abbas Naser) changes the status with `updateStatus` / `reject`,
//    and supplies the pickup times through `pickupSchedule` (screen 9.5).
//

import Foundation
import Observation
import OSLog
import FirebaseFirestore

enum PlaceOrderError: LocalizedError, Equatable {
    /// The slot filled up while the customer was on Review Order (screen 3.2).
    case slotFull
    /// The slot's time has passed, or it's no longer offered (not the same as full).
    case slotExpired
    case pickupUnavailable
    /// The offer ended while the customer was on Review Order.
    case offerExpired
    /// Approved, but its start date hasn't come yet (F05, #141).
    case offerNotStarted
    /// The voucher is no longer in the wallet (already used or returned elsewhere).
    case voucherUnavailable
    /// The voucher can't be used on this order: expired, another business or below its minimum.
    case voucherNotApplicable(VoucherIssue)
    /// A basket order (F11) with no items.
    case emptyBasket
    /// A delivery order (F11) without an address.
    case deliveryAddressMissing
    /// More than the offer has left ("Only 6 left"); 0 means it sold out (Ali's note on #108).
    case notEnoughLeft(Int)
    /// The business stopped taking orders (pickup or delivery) while the customer was checking out.
    case notTakingOrders

    var errorDescription: String? {
        switch self {
        case .slotFull: AppText.string("Time slot unavailable")
        case .slotExpired: AppText.string("Pickup time passed")
        case .pickupUnavailable: AppText.string("Pickup unavailable")
        case .offerExpired: AppText.string("Offer ended")
        case .offerNotStarted: AppText.string("Offer not started yet")
        case .voucherUnavailable: AppText.string("Voucher unavailable")
        case .voucherNotApplicable: AppText.string("Voucher can't be used")
        case .emptyBasket: AppText.string("Your basket is empty")
        case .deliveryAddressMissing: AppText.string("Add a delivery address")
        case .notEnoughLeft(let left): left == 0 ? AppText.string("Sold out") : AppText.string("Only \(left) left")
        case .notTakingOrders: AppText.string("Not taking orders")
        }
    }

    var recoverySuggestion: String? {
        switch self {
        case .slotFull: AppText.string("This pickup time just filled up. Please choose another time.")
        case .slotExpired: AppText.string("This pickup time is no longer available. Please choose another time.")
        case .pickupUnavailable: AppText.string("This business isn't taking pickup orders right now.")
        case .offerExpired: AppText.string("This offer has ended, so it can't be ordered any more.")
        case .offerNotStarted: AppText.string("This offer hasn't started yet. You can order it from its start date.")
        case .voucherUnavailable: AppText.string("This voucher is no longer in your wallet. Remove it or choose another one.")
        case .voucherNotApplicable(let issue): AppText.string("\(issue.message) Remove it or choose another one.")
        case .emptyBasket: AppText.string("Add at least one item before checking out.")
        case .deliveryAddressMissing: AppText.string("Enter the address the order should be delivered to.")
        case .notEnoughLeft(let left):
            left == 0 ? AppText.string("This offer has sold out, so it can't be ordered any more.")
                      : AppText.string("Only \(left) of this offer \(left == 1 ? "is" : "are") left. Lower the quantity to order.")
        case .notTakingOrders: AppText.string("This business isn't taking orders right now. Please try again later.")
        }
    }
}

/// A business's pickup times and how many orders each one takes, from the seller's
/// pickup settings (F09 screen 9.5).
struct PickupSchedule: Hashable {
    /// Upcoming pickup times; empty when the business isn't taking orders.
    var times: [Date]
    var maxOrdersPerSlot: Int
}

@Observable
final class OrderStore {
    private(set) var orders: [PickupOrder] = []
    private(set) var vouchers: [Voucher]
    /// Slots that are full, keyed by business.
    private var fullSlots: [UUID: Set<Date>] = [:]
    /// Live booking counts per business and pickup time (`SlotRecord.key`), from Firestore.
    private var liveBookings: [UUID: [String: Int]] = [:]

    /// Set by the app once F09 is merged: returns the seller's pickup schedule, or nil for a
    /// business that hasn't set up pickup in the app (it gets the demo slots). The second
    /// argument is the time to list slots from.
    @ObservationIgnored var pickupSchedule: ((Business, Date) -> PickupSchedule?)?

    init(vouchers: [Voucher] = SampleData.vouchers, includeSampleHistory: Bool = true) {
        self.vouchers = vouchers
        if includeSampleHistory { addSampleHistory() }
    }

    // MARK: Queries

    /// The signed-in customer's own orders (My orders, the Profile count). Live, the store
    /// also holds other customers' orders while a seller's queue is open (BE-5), and those
    /// must never show here, nor the last account's after a switch (Ali's test on #139).
    private var myOrders: [PickupOrder] {
        guard Backend.isLive else { return orders }
        guard let uid = followedCustomerUID else { return [] }
        return orders.filter { $0.customerUID == uid }
    }

    var activeOrders: [PickupOrder] {
        myOrders.filter { $0.status.isActive }.sorted { $0.pickupTime < $1.pickupTime }
    }

    var pastOrders: [PickupOrder] {
        myOrders.filter { !$0.status.isActive }.sorted { $0.placedAt > $1.placedAt }
    }

    func order(id: UUID) -> PickupOrder? { orders.first { $0.id == id } }

    /// Vouchers that haven't expired, soonest expiry first (screen 3.1, element 6).
    func usableVouchers(now: Date = .now) -> [Voucher] {
        vouchers
            .filter { !$0.isExpired(at: now) }
            .sorted { ($0.expiresAt ?? .distantFuture) < ($1.expiresAt ?? .distantFuture) }
    }

    /// With `noticeDays` (an "Order a day ahead" offer) the times start that many days later.
    func slots(for business: Business, now: Date = .now, noticeDays: Int = 0) -> [PickupSlot] {
        let calendar = Calendar.current
        let later = calendar.date(byAdding: .day, value: noticeDays, to: now) ?? now
        if var schedule = pickupSchedule?(business, now) {
            if noticeDays > 0 {
                // The first open day after the notice, listed from its start.
                let firstDay = calendar.startOfDay(for: later)
                schedule.times = (0..<7).lazy
                    .compactMap { calendar.date(byAdding: .day, value: $0, to: firstDay) }
                    .compactMap { self.pickupSchedule?(business, $0)?.times }
                    .first { !$0.isEmpty } ?? []
            }
            // The seller's own times: a slot is full once it has as many orders as the seller
            // allows. Collected orders still count; only rejected or cancelled ones free a place.
            return schedule.times.map { time in
                let isFull = booked(business, at: time) >= schedule.maxOrdersPerSlot
                    || fullSlots[business.id]?.contains(time) == true
                return PickupSlot(time: time, isFull: isFull)
            }
        }
        return Self.upcomingSlotTimes(now: later).enumerated().map { index, time in
            // The 4th slot is full in the demo, to show the "Time slot unavailable" state (screen 3.2).
            // The 4th demo slot shows the "Time slot unavailable" state, in demo mode only:
            // with Firebase, a time is full only when its real bookings say so (Ali's note on #108).
            let isFull = (index == 3 && !Backend.isLive) || fullSlots[business.id]?.contains(time) == true
                || (Backend.isLive && booked(business, at: time) >= Self.demoSlotCapacity)
            return PickupSlot(time: time, isFull: isFull)
        }
    }

    /// Orders a business can take at one demo pickup time, when it has no pickup settings yet.
    static let demoSlotCapacity = 3

    /// How many orders one pickup time can take.
    func slotCapacity(for business: Business, now: Date = .now) -> Int {
        pickupSchedule?(business, now)?.maxOrdersPerSlot ?? Self.demoSlotCapacity
    }

    /// Pickup orders booked at a time. Live, this counts every customer's orders
    /// (businesses/{id}/slots); in demo mode only the orders on this phone.
    private func booked(_ business: Business, at time: Date) -> Int {
        // Only pickup orders take a pickup place; a delivery at the same time doesn't.
        let local = orders.filter {
            $0.business.id == business.id && $0.pickupTime == time && $0.fulfilment == .pickup
                && $0.status != .rejected && $0.status != .cancelled
        }.count
        guard Backend.isLive else { return local }
        return max(local, liveBookings[business.id]?[SlotRecord.key(time)] ?? 0)
    }

    /// Live booking counts for a business, keyed by `SlotRecord.key(_:)`. Review order
    /// reloads its times when these change.
    func bookingCounts(for business: Business) -> [String: Int] {
        liveBookings[business.id] ?? [:]
    }

    /// Slots for one offer: only times before the offer ends can be picked.
    func slots(for offer: Offer, now: Date = .now) -> [PickupSlot] {
        slots(for: offer.business, now: now, noticeDays: offer.noticeDays)
            .filter { $0.time < offer.endsAt }
    }

    /// Demo slots for a business without pickup settings: four slots, 30 minutes apart,
    /// from the next whole hour. The list moves forward when the hour
    /// changes: at 6:55 it is 7:00–8:30, at 7:01 it is 8:00–9:30. `bookableSlot(_:for:now:)`
    /// therefore also accepts a slot from the previous hour's list while it is still ahead,
    /// when the current list no longer has it.
    static func upcomingSlotTimes(now: Date = .now, calendar: Calendar = .current) -> [Date] {
        let start = calendar.dateInterval(of: .hour, for: now)?.end ?? now.addingTimeInterval(3600)
        return (0..<4).map { start.addingTimeInterval(Double($0) * 30 * 60) }
    }

    /// The slot as it stands now, or nil when it can no longer be booked: its time has
    /// passed, it falls at or after the offer's end, or it isn't in the current list or
    /// the previous hour's list. A slot picked at 6:55 for 7:30 is still bookable at 7:01,
    /// even though the list has moved on to 8:00–9:30 (re-review fix).
    func bookableSlot(_ slot: PickupSlot, for offer: Offer, now: Date = .now) -> PickupSlot? {
        bookableSlot(slot, for: offer.business, before: offer.endsAt, now: now,
                     noticeDays: offer.noticeDays)
    }

    /// The same check for a business, used by basket orders (F11), which aren't tied to
    /// one offer's end time.
    func bookableSlot(_ slot: PickupSlot, for business: Business, before end: Date = .distantFuture,
                      now: Date = .now, noticeDays: Int = 0) -> PickupSlot? {
        guard slot.time > now, slot.time < end else { return nil }
        if noticeDays > 0 {
            let calendar = Calendar.current
            guard let later = calendar.date(byAdding: .day, value: noticeDays, to: now),
                  slot.time >= calendar.startOfDay(for: later) else { return nil }
        }
        // The current list decides whether a time is full. The previous hour's list is only
        // a fallback for a time picked just before the hour changed. Checking both lists made
        // the 2nd demo time look full, because it is the 4th (always full) time in the
        // previous hour's list (Mohamed's test on #52 and #84).
        if let current = slots(for: business, now: now, noticeDays: noticeDays).first(where: { $0.time == slot.time }) {
            return current
        }
        return slots(for: business, now: now.addingTimeInterval(-3600), noticeDays: noticeDays)
            .first { $0.time == slot.time }
    }

    // MARK: Actions

    /// Places a pickup order (screen 3.1 -> 3.3). Throws if the slot filled up (screen 3.2),
    /// the slot's time has passed, the offer ended, or the voucher left the wallet or
    /// doesn't apply to this order.
    ///
    /// Live, prefer the `async` version: it books the slot and uses the voucher in one
    /// Firestore transaction, so two customers can't take the last place.
    @discardableResult
    func placeOrder(offer: Offer, quantity: Int, slot: PickupSlot, voucher: Voucher?,
                    customerName: String = PickupOrder.defaultCustomerName,
                    now: Date = .now) throws -> PickupOrder {
        let order = try makeOrder(offer: offer, quantity: quantity, slot: slot, voucher: voucher,
                                  customerName: customerName, now: now)
        finishPlacing(order)
        if Backend.isLive { saveNewOrder(order) }
        return order
    }

    /// Places a pickup order and, when the app is live, saves it in one Firestore transaction:
    /// the slot's booking count goes up only if it still has room (otherwise `slotFull`), and
    /// the voucher leaves the wallet only if it is still there (otherwise `voucherUnavailable`).
    @discardableResult
    func placeOrder(offer: Offer, quantity: Int, slot: PickupSlot, voucher: Voucher?,
                    customerName: String = PickupOrder.defaultCustomerName,
                    now: Date = .now) async throws -> PickupOrder {
        var order = try makeOrder(offer: offer, quantity: quantity, slot: slot, voucher: voucher,
                                  customerName: customerName, now: now)
        if Backend.isLive {
            // The transaction gives the order the next shared number (counters/orders).
            order.number = try await saveNewOrderInTransaction(order)
        }
        finishPlacing(order, walletAlreadyUpdated: Backend.isLive)
        return order
    }

    /// Checks an offer order and builds it, without changing anything.
    private func makeOrder(offer: Offer, quantity: Int, slot: PickupSlot, voucher: Voucher?,
                           customerName: String, now: Date) throws -> PickupOrder {
        // A business that switched off "Accepting pickup orders" (F09) takes no new orders,
        // also from a prize's "Use in a pickup order" (Ali's note on #108).
        guard offer.pickupAvailable, offer.business.isTakingOrders else { throw PlaceOrderError.pickupUnavailable }
        guard !offer.isExpired(at: now) else { throw PlaceOrderError.offerExpired }
        guard offer.hasStarted(at: now) else { throw PlaceOrderError.offerNotStarted }
        if let left = offer.quantityLeft, quantity > left { throw PlaceOrderError.notEnoughLeft(left) }
        // Re-check the slot at the moment of placing. A slot that is no longer offered
        // (its time passed, or it falls after the offer ends) is expired, not full.
        guard let current = bookableSlot(slot, for: offer, now: now) else {
            throw PlaceOrderError.slotExpired
        }
        guard !current.isFull else { throw PlaceOrderError.slotFull }
        // The store checks the wallet itself, so callers (F04, F09) can't reuse a voucher.
        if let voucher {
            guard let stored = vouchers.first(where: { $0.id == voucher.id }) else {
                throw PlaceOrderError.voucherUnavailable
            }
            // Check the wallet's copy, so a caller can't change the voucher's rules.
            let base = PriceSummary(offer: offer, quantity: quantity, voucher: nil)
            if let issue = stored.issue(for: offer, orderAmount: base.subtotal - base.offerDiscount, now: now) {
                throw PlaceOrderError.voucherNotApplicable(issue)
            }
        }
        let walletVoucher = voucher.flatMap { chosen in vouchers.first { $0.id == chosen.id } }

        var order = PickupOrder(
            id: UUID(),
            number: previewNextOrderNumber,
            pickupCode: String(format: "%04d", Int.random(in: 0...9999)),
            offer: offer,
            quantity: quantity,
            pickupTime: slot.time,
            voucher: walletVoucher,
            price: PriceSummary(offer: offer, quantity: quantity, voucher: walletVoucher),
            placedAt: now,
            customerName: customerName.trimmingCharacters(in: .whitespaces).isEmpty
                ? PickupOrder.defaultCustomerName : customerName,
            status: .placed,
            statusUpdatedAt: now,
            placedByCurrentUser: true)
        order.customerUID = Backend.currentUserID
        return order
    }

    /// Adds a placed order on this phone and takes its voucher out of the wallet.
    private func finishPlacing(_ order: PickupOrder, walletAlreadyUpdated: Bool = false) {
        noteOrderNumber(order.number)
        if let voucher = order.voucher {
            if walletAlreadyUpdated {
                vouchers.removeAll { $0.id == voucher.id }
            } else {
                removeFromWallet(voucherID: voucher.id)
            }
        }
        // The live listener may already have added it.
        orders.removeAll { $0.id == order.id }
        orders.insert(order, at: 0)
    }

    /// Places a basket order from F11 checkout (Hussain Mohammed). The lines already carry the
    /// prices after today's offer; `offer` is that offer, if one applies. Pickup orders re-check
    /// the slot like `placeOrder`. Delivery orders need an address and get the time of the slot
    /// passed in, or one hour from now. Vouchers aren't used on basket orders yet.
    @discardableResult
    func placeBasketOrder(business: Business, lines: [OrderLine], offer: Offer?, slot: PickupSlot?,
                          fulfilment: OrderFulfilment, deliveryAddress: String? = nil,
                          deliveryFee: Double = 0, payment: PaymentMethod,
                          customerName: String = PickupOrder.defaultCustomerName,
                          now: Date = .now, noticeDays: Int = 0) throws -> PickupOrder {
        // Line prices are taken as passed in by the basket (F11). Unlike vouchers, the store
        // doesn't re-check them against the menu; that moves to the backend later.
        // A line set to 0 is left out, and a basket with nothing left is empty.
        let basket = lines.filter { $0.quantity > 0 }
        guard !basket.isEmpty else { throw PlaceOrderError.emptyBasket }
        // Same rule as `makeOrder`: no orders while the business is closed (Business page shows
        // "Not taking orders today").
        guard business.isTakingOrders else { throw PlaceOrderError.notTakingOrders }
        let time: Date
        let address: String?
        switch fulfilment {
        case .pickup:
            guard let slot, let current = bookableSlot(slot, for: business, now: now,
                                                     noticeDays: noticeDays) else {
                throw PlaceOrderError.slotExpired
            }
            guard !current.isFull else { throw PlaceOrderError.slotFull }
            time = current.time
            address = nil
        case .delivery:
            let trimmed = deliveryAddress?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !trimmed.isEmpty else { throw PlaceOrderError.deliveryAddressMissing }
            // A chosen delivery time must still be ahead; without one, about an hour from now.
            if let slot {
                guard slot.time > now else { throw PlaceOrderError.slotExpired }
                time = slot.time
            } else {
                let day = Calendar.current.date(byAdding: .day, value: noticeDays, to: now) ?? now
                time = day.addingTimeInterval(3600)
            }
            address = trimmed
        }

        var order = PickupOrder(
            id: UUID(),
            number: previewNextOrderNumber,
            pickupCode: String(format: "%04d", Int.random(in: 0...9999)),
            offer: Self.referenceOffer(for: business, lines: basket, todaysOffer: offer, now: now),
            quantity: basket.reduce(0) { $0 + $1.quantity },
            pickupTime: time,
            voucher: nil,
            price: PriceSummary(lines: basket, deliveryFee: fulfilment == .delivery ? deliveryFee : 0),
            placedAt: now,
            customerName: customerName.trimmingCharacters(in: .whitespaces).isEmpty
                ? PickupOrder.defaultCustomerName : customerName,
            status: .placed,
            statusUpdatedAt: now,
            lines: basket,
            fulfilment: fulfilment,
            deliveryAddress: address,
            payment: payment,
            placedByCurrentUser: true)
        order.customerUID = Backend.currentUserID

        finishPlacing(order)
        if Backend.isLive { saveNewOrder(order) }
        return order
    }

    /// The order number the next order will get, shown on the BenefitPay screen (F11)
    /// before the order is placed.
    var previewNextOrderNumber: String { "W-\(lastOrderNumber + 1)" }

    /// Every order has an `offer` (F09 and the order screens read its business and photo).
    /// A basket order uses today's offer when it is still running for this business;
    /// otherwise a reference offer for the business with no discount.
    private static func referenceOffer(for business: Business, lines: [OrderLine],
                                       todaysOffer: Offer?, now: Date) -> Offer {
        if let todaysOffer, todaysOffer.business.id == business.id, !todaysOffer.isExpired(at: now),
           todaysOffer.hasStarted(at: now) {
            return todaysOffer
        }
        return Offer(title: "Basket order", itemName: lines[0].name, business: business,
                     originalPrice: lines[0].listPrice, discountPercent: 0,
                     endsAt: .distantFuture, symbol: lines[0].symbol)
    }

    /// Customer cancels before the seller accepts. The voucher goes back to the wallet.
    func cancel(orderID: UUID) {
        guard let index = orders.firstIndex(where: { $0.id == orderID }),
              orders[index].canCancel else { return }
        orders[index].status = .cancelled
        orders[index].statusUpdatedAt = .now
        returnVoucher(at: index)
        saveStatus(of: orders[index], freesSlot: true)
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
        orders[index].statusUpdatedAt = .now
        saveStatus(of: orders[index], freesSlot: status == .rejected || status == .cancelled)
        return true
    }

    /// Called by the seller with a reason (F09, screen 9.3). A cash order was never charged,
    /// a BenefitPay order is refunded, and the voucher returns to the wallet (screen 3.6).
    /// Only a placed or accepted order can be rejected.
    @discardableResult
    func reject(orderID: UUID, reason: String) -> Bool {
        guard let index = orders.firstIndex(where: { $0.id == orderID }),
              orders[index].status.canChange(to: .rejected) else { return false }
        orders[index].status = .rejected
        orders[index].statusUpdatedAt = .now
        orders[index].rejectionReason = reason
        returnVoucher(at: index)
        saveStatus(of: orders[index], freesSlot: true)
        return true
    }

    // MARK: Wallet (F04)

    /// Saves a voucher won or redeemed in F04. Adding the same voucher twice does nothing.
    /// Live, it is saved in the customer's wallet (users/{uid}/vouchers).
    func addVoucher(_ voucher: Voucher) {
        guard !vouchers.contains(where: { $0.id == voucher.id }) else { return }
        vouchers.append(voucher)
        if Backend.isLive, let uid = Backend.currentUserID {
            _ = try? walletDocument(uid, voucher.id).setData(from: VoucherRecord(voucher))
        }
    }

    /// The seller scanned the voucher's code at the door (F04 screen 4.4), so it leaves the
    /// wallet. Returns false when it isn't in the wallet any more.
    @discardableResult
    func markVoucherUsed(id: UUID) -> Bool {
        guard vouchers.contains(where: { $0.id == id }) else { return false }
        removeFromWallet(voucherID: id)
        return true
    }

    private func removeFromWallet(voucherID: UUID) {
        vouchers.removeAll { $0.id == voucherID }
        if Backend.isLive, let uid = Backend.currentUserID {
            walletDocument(uid, voucherID).delete()
        }
    }

    /// Lets the demo mark a slot as full so screen 3.2 can be tested.
    func markSlotFull(_ slot: PickupSlot, business: Business) {
        fullSlots[business.id, default: []].insert(slot.time)
    }

    private var lastOrderNumber = 1041

    /// Gives a rejected or cancelled order's voucher back. Live, only the customer's own phone
    /// can write their wallet, so a seller's phone leaves it to the customer's listener.
    private func returnVoucher(at index: Int) {
        guard let voucher = orders[index].voucher, !orders[index].voucherReturned else { return }
        if Backend.isLive, orders[index].customerUID != Backend.currentUserID { return }
        orders[index].voucherReturned = true
        addVoucher(voucher)
    }

    // MARK: Live sync (BE-4)

    /// Follows the signed-in customer's orders and wallet in Firestore until the task ends.
    /// Started once by the app (WafferApp). Does nothing in demo mode.
    func follow() async {
        guard Backend.isLive, let uid = try? await Backend.ensureSignedIn() else { return }
        async let ordersFollowed: Void = followOrders(uid: uid)
        async let walletFollowed: Void = followWallet(uid: uid)
        async let counterFollowed: Void = followOrderCounter()
        _ = await (ordersFollowed, walletFollowed, counterFollowed)
    }

    /// Follows counters/orders, so the number shown before placing (F11's BenefitPay
    /// screen) is the next one across all customers, not just this phone.
    private func followOrderCounter() async {
        let query = Backend.collection(FirestorePath.counters)
            .whereField(FieldPath.documentID(), isEqualTo: Self.orderCounterID)
        for await last in Backend.listen(to: query, { snapshot in
            snapshot.documents.first?.get("last") as? Int
        }) {
            if let last { lastOrderNumber = max(lastOrderNumber, last) }
        }
    }

    /// Keeps `lastOrderNumber` at least at a number given out, e.g. "W-1042".
    private func noteOrderNumber(_ number: String) {
        if let value = Int(number.dropFirst(2)) { lastOrderNumber = max(lastOrderNumber, value) }
    }

    /// Changes an order's number on this phone once Firestore has given it its shared number.
    private func renumber(_ orderID: UUID, to number: String) {
        guard let index = orders.firstIndex(where: { $0.id == orderID }),
              orders[index].number != number else { return }
        orders[index].number = number
        noteOrderNumber(number)
    }

    /// Follows the booking counts of one business's pickup times while Review order is open,
    /// so a time another customer just filled shows as full.
    func followSlots(for business: Business) async {
        guard Backend.isLive, (try? await Backend.ensureSignedIn()) != nil else { return }
        let query = slotsCollection(business.id)
            .whereField("time", isGreaterThan: Date.now.addingTimeInterval(-3600))
        for await counts in Backend.listen(to: query, { snapshot in
            var counts: [String: Int] = [:]
            for document in snapshot.documents {
                if let record = try? document.data(as: SlotRecord.self) {
                    counts[SlotRecord.key(record.time)] = record.booked
                }
            }
            return counts
        }) {
            liveBookings[business.id] = counts
        }
    }

    /// The customer whose orders `followOrders` follows, i.e. the signed-in account (or the
    /// anonymous user before sign-in). nil until `follow()` has started. Observed, so My
    /// orders refreshes when the account changes.
    private var followedCustomerUID: String?

    private func followOrders(uid: String) async {
        // A different account on this phone (log out, then sign in or sign up): drop every
        // order that isn't this customer's. A seller's queue loads its orders again when it
        // opens (followBusinessOrders), so nothing is lost.
        if followedCustomerUID != uid {
            orders.removeAll { $0.customerUID != uid }
            followedCustomerUID = uid
        }
        let query = Backend.collection(FirestorePath.orders).whereField("customerUID", isEqualTo: uid)
        for await records in Backend.listen(to: query, { snapshot in
            snapshot.documents.compactMap { document in
                (try? document.data(as: OrderRecord.self)).map { (document.documentID, $0) }
            }
        }) {
            applyRemoteOrders(records, uid: uid)
        }
    }

    /// Replaces this customer's orders with the ones in Firestore. Orders of other customers
    /// (a seller's queue, BE-5) are kept; the demo history is dropped once live.
    private func applyRemoteOrders(_ records: [(String, OrderRecord)], uid: String) {
        let remote = records.compactMap { $0.1.order(id: $0.0, currentUID: uid) }
        let others = orders.filter { $0.customerUID != nil && $0.customerUID != uid }
        orders = remote + others
        // Order numbers carry on from the customer's highest one.
        let highest = remote.compactMap { Int($0.number.dropFirst(2)) }.max() ?? 0
        lastOrderNumber = max(lastOrderNumber, highest)
        // A seller rejected an order on their phone: its voucher comes back here, once.
        for order in remote where (order.status == .rejected || order.status == .cancelled)
            && order.voucher != nil && !order.voucherReturned {
            guard let index = orders.firstIndex(where: { $0.id == order.id }) else { continue }
            returnVoucher(at: index)
            Backend.collection(FirestorePath.orders).document(order.id.uuidString)
                .updateData(["voucherReturned": true])
        }
    }

    /// Follows every order placed at one business while the seller's order queue is open
    /// (F09, BE-5). They sit next to the signed-in customer's own orders, so
    /// `merchantOrders(for:)`, `updateStatus(orderID:to:)` and `reject(orderID:reason:)` work
    /// on them as before. Stops when the calling task ends. Does nothing in demo mode.
    func followBusinessOrders(_ businessID: UUID) async {
        guard Backend.isLive, let uid = try? await Backend.ensureSignedIn() else { return }
        let query = Backend.collection(FirestorePath.orders)
            .whereField("businessID", isEqualTo: businessID.uuidString)
        for await records in Backend.listen(to: query, { snapshot in
            snapshot.documents.compactMap { document in
                (try? document.data(as: OrderRecord.self)).map { (document.documentID, $0) }
            }
        }) {
            applyBusinessOrders(records, businessID: businessID, uid: uid)
        }
    }

    /// Replaces other customers' orders at one business with the ones in Firestore. The
    /// signed-in customer's own orders stay as `followOrders` keeps them.
    private func applyBusinessOrders(_ records: [(String, OrderRecord)], businessID: UUID, uid: String) {
        let remote = records.compactMap { $0.1.order(id: $0.0, currentUID: uid) }
            .filter { $0.customerUID != uid }
        let remoteIDs = Set(remote.map(\.id))
        let kept = orders.filter { order in
            !remoteIDs.contains(order.id)
                && !(order.business.id == businessID && order.customerUID != nil && order.customerUID != uid)
        }
        orders = kept + remote
    }

    private func followWallet(uid: String) async {
        let wallet = Backend.userCollection(uid, FirestorePath.vouchers)
        var checkedNewWallet = false
        for await records in Backend.listen(to: wallet, { snapshot in
            snapshot.documents.compactMap { document in
                (try? document.data(as: VoucherRecord.self)).map { (document.documentID, $0) }
            }
        }) {
            if records.isEmpty, !checkedNewWallet {
                checkedNewWallet = true
                await addDemoVouchersIfNewWallet(uid: uid)
            }
            vouchers = records.compactMap { $0.1.voucher(id: $0.0) }
        }
    }

    /// A new account gets the two demo vouchers once, so the voucher picker can be tried
    /// before F04 (Play & Win) gives real ones. Remembered on users/{uid}.
    private func addDemoVouchersIfNewWallet(uid: String) async {
        let user = Backend.userDocument(uid)
        guard let snapshot = try? await user.getDocument(),
              snapshot.get("demoVouchersAdded") as? Bool != true else { return }
        let batch = Backend.db.batch()
        for voucher in SampleData.vouchers {
            _ = try? batch.setData(from: VoucherRecord(voucher), forDocument: walletDocument(uid, UUID()))
        }
        batch.setData(["demoVouchersAdded": true], forDocument: user, merge: true)
        do { try await batch.commit() } catch {
            Backend.log.error("Demo vouchers not added: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Saves a new order from the non-async paths (basket orders from F11, and the non-async
    /// `placeOrder`), in the background: the order with the next shared number, and its slot
    /// booking. These callers already showed the order, so a full slot isn't refused here;
    /// if the shared number differs from the one shown, the order on this phone is updated.
    private func saveNewOrder(_ order: PickupOrder) {
        guard let uid = order.customerUID ?? Backend.currentUserID else {
            Backend.log.error("Order \(order.number, privacy: .public) not saved: nobody is signed in.")
            return
        }
        let record = OrderRecord(order, customerUID: uid)
        let orderRef = Backend.collection(FirestorePath.orders).document(order.id.uuidString)
        let counterRef = orderCounterDocument
        let slotRef = order.fulfilment == .pickup ? slotDocument(order.business.id, order.pickupTime) : nil
        let floor = lastOrderNumber - 1
        Task {
            do {
                let value = try await Backend.db.runTransaction { transaction, errorPointer in
                    do {
                        let last = try transaction.getDocument(counterRef).get("last") as? Int ?? 0
                        let next = max(last, floor) + 1
                        var numbered = record
                        numbered.number = "W-\(next)"
                        transaction.setData(["last": next], forDocument: counterRef, merge: true)
                        try transaction.setData(from: numbered, forDocument: orderRef)
                        if let slotRef {
                            transaction.setData(["time": record.pickupTime, "booked": FieldValue.increment(Int64(1))],
                                                forDocument: slotRef, merge: true)
                        }
                        return next
                    } catch {
                        errorPointer?.pointee = error as NSError
                        return nil
                    }
                }
                if let next = value as? Int { renumber(order.id, to: "W-\(next)") }
            } catch {
                Backend.log.error("Order not saved: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    /// Saves a new offer order in one transaction: books the slot only if it still has room
    /// and uses the voucher only if it is still in the wallet. Firestore runs the body on its
    /// own queue, so it only uses the values copied in below. All reads come before the
    /// writes, as Firestore requires.
    /// Returns the order's shared number, e.g. "W-1043".
    private func saveNewOrderInTransaction(_ order: PickupOrder) async throws -> String {
        let uid = try await Backend.ensureSignedIn()
        let record = OrderRecord(order, customerUID: uid)
        let counterRef = orderCounterDocument
        // Never below a number this phone already showed (the demo history starts at 1041).
        let floor = lastOrderNumber
        let orderRef = Backend.collection(FirestorePath.orders).document(order.id.uuidString)
        let slotRef = order.fulfilment == .pickup ? slotDocument(order.business.id, order.pickupTime) : nil
        let capacity = slotCapacity(for: order.business)
        let voucherRef = order.voucher.map { walletDocument(uid, $0.id) }
        let errorDomain = Self.errorDomain
        do {
            let value = try await Backend.db.runTransaction { transaction, errorPointer in
                do {
                    let booked = try slotRef.map { try transaction.getDocument($0).get("booked") as? Int ?? 0 } ?? 0
                    let voucherExists = try voucherRef.map { try transaction.getDocument($0).exists } ?? true
                    let last = try transaction.getDocument(counterRef).get("last") as? Int ?? 0
                    if slotRef != nil, booked >= capacity {
                        errorPointer?.pointee = NSError(domain: errorDomain, code: 1)
                        return nil
                    }
                    if !voucherExists {
                        errorPointer?.pointee = NSError(domain: errorDomain, code: 2)
                        return nil
                    }
                    if let slotRef {
                        transaction.setData(["time": record.pickupTime, "booked": booked + 1],
                                            forDocument: slotRef, merge: true)
                    }
                    if let voucherRef { transaction.deleteDocument(voucherRef) }
                    let next = max(last, floor) + 1
                    var numbered = record
                    numbered.number = "W-\(next)"
                    transaction.setData(["last": next], forDocument: counterRef, merge: true)
                    try transaction.setData(from: numbered, forDocument: orderRef)
                    return next
                } catch {
                    errorPointer?.pointee = error as NSError
                    return nil
                }
            }
            // The transaction only finishes without an error after returning the number.
            return "W-\((value as? Int) ?? floor + 1)"
        } catch let error as NSError where error.domain == errorDomain {
            // 1: the time filled up; 2: the voucher left the wallet.
            throw error.code == 1 ? PlaceOrderError.slotFull : PlaceOrderError.voucherUnavailable
        }
    }

    nonisolated private static let errorDomain = "Waffer.PlaceOrder"
    nonisolated private static let orderCounterID = "orders"

    private var orderCounterDocument: DocumentReference {
        Backend.collection(FirestorePath.counters).document(Self.orderCounterID)
    }

    /// Saves a status change. A rejected or cancelled pickup order gives its slot place back.
    private func saveStatus(of order: PickupOrder, freesSlot: Bool) {
        guard Backend.isLive else { return }
        var fields: [String: Any] = [
            "status": order.status.rawValue,
            "statusUpdatedAt": order.statusUpdatedAt ?? Date.now,
            "voucherReturned": order.voucherReturned,
        ]
        if let reason = order.rejectionReason { fields["rejectionReason"] = reason }
        Backend.collection(FirestorePath.orders).document(order.id.uuidString).updateData(fields)
        if freesSlot, order.fulfilment == .pickup {
            slotDocument(order.business.id, order.pickupTime)
                .updateData(["booked": FieldValue.increment(Int64(-1))])
        }
    }

    private func walletDocument(_ uid: String, _ voucherID: UUID) -> DocumentReference {
        Backend.userCollection(uid, FirestorePath.vouchers).document(voucherID.uuidString)
    }

    private func slotsCollection(_ businessID: UUID) -> CollectionReference {
        Backend.collection(FirestorePath.businesses).document(businessID.uuidString)
            .collection(FirestorePath.slots)
    }

    private func slotDocument(_ businessID: UUID, _ time: Date) -> DocumentReference {
        slotsCollection(businessID).document(SlotRecord.key(time))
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
