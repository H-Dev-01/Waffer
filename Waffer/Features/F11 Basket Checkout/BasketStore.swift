//
//  BasketStore.swift
//  Waffer
//
//  F11 – Basket and Checkout
//  Figma: Basket & checkout · F11 (Basket, Checkout, BenefitPay confirm, Order confirmed)
//  Developer: Hussain Mohammed (202402183)
//
//  One basket per home business: items from a different business start a new
//  basket. Each item keeps its own live offer (F01 `offer(for: item)`), so two
//  items with different offers are both discounted (e.g. 20% off the machboos
//  tray and 10% off the mathrooba pot). Checkout turns the basket into an order
//  for the seller's queue (F09).
//

import Foundation
import Observation

struct BasketLine: Identifiable, Hashable {
    var id: UUID { item.id }
    let item: MenuItem
    var quantity: Int
    /// The live offer for this item when it was added, if the offer names this item.
    var offer: Offer?
}

@Observable
final class BasketStore {
    private(set) var lines: [BasketLine] = []

    static let deliveryFee = 1.000
    static let maxQuantity = 20

    var business: Business? { lines.first?.item.business }
    var isEmpty: Bool { lines.isEmpty }
    var itemCount: Int { lines.reduce(0) { $0 + $1.quantity } }

    // MARK: Prices

    /// Whether an offer is for this item: same business and it names the item.
    static func offer(_ offer: Offer?, isFor item: MenuItem) -> Bool {
        guard let offer, offer.business.id == item.business.id else { return false }
        return offer.itemName.compare(item.name, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
    }

    /// The line's offer while it's live: started (F05 start date, #141) and not ended.
    func liveOffer(for line: BasketLine, now: Date = .now) -> Offer? {
        guard let offer = line.offer, offer.hasStarted(at: now), !offer.isExpired(at: now) else { return nil }
        return offer
    }

    /// Price of one of the line's items after its offer.
    func unitPrice(_ line: BasketLine) -> Double {
        guard let offer = liveOffer(for: line) else { return line.item.price }
        return line.item.price * Double(100 - offer.discountPercent) / 100
    }

    var subtotal: Double { lines.reduce(0) { $0 + $1.item.price * Double($1.quantity) } }
    var total: Double { lines.reduce(0) { $0 + unitPrice($1) * Double($1.quantity) } }
    var offerDiscount: Double { subtotal - total }

    /// The live offers in the basket, once each, in basket order.
    var appliedOffers: [Offer] {
        var seen = Set<UUID>()
        return lines.compactMap { liveOffer(for: $0) }.filter { seen.insert($0.id).inserted }
    }

    /// The longest notice any offer in the basket needs ("Order a day ahead").
    var noticeDays: Int { appliedOffers.map(\.noticeDays).max() ?? 0 }

    /// The order's offer for F03 (shown on the order): the first live offer in the basket.
    /// The real discount is in each line's `unitPrice`.
    var referenceOffer: Offer? { appliedOffers.first }

    /// Label for the discount row: one offer by its percent, more than one together.
    var offerLabel: String {
        let offers = appliedOffers
        if offers.count == 1, let offer = offers.first { return AppText.string("Today's offer (\(offer.discountPercent)% off)") }
        return AppText.string("Today's offers (\(offers.count))")
    }

    /// "1 item", "3 items".
    static func itemCountText(_ count: Int) -> String {
        AppText.isArabic ? AppText.arabicCount(count, one: "صنف واحد", two: "صنفان", few: "أصناف", many: "صنفًا")
                         : count == 1 ? "1 item" : "\(count) items"
    }

    var orderLines: [OrderLine] {
        lines.map { OrderLine(item: $0.item, quantity: $0.quantity, unitPrice: unitPrice($0)) }
    }

    func quantity(of item: MenuItem) -> Int { lines.first { $0.item.id == item.id }?.quantity ?? 0 }

    /// True when adding this item would replace a basket from another business.
    func wouldReplaceBasket(with item: MenuItem) -> Bool {
        guard let business else { return false }
        return business.id != item.business.id
    }

    // MARK: Changes

    /// Adds an item with its offer (F01 `offer(for: item)`). The offer is only kept when it
    /// names this item; adding the item again refreshes it.
    func add(_ item: MenuItem, quantity: Int, offer: Offer?) {
        if wouldReplaceBasket(with: item) { lines.removeAll() }
        let itemOffer = Self.offer(offer, isFor: item) ? offer : nil
        let limit = Self.limit(offer: itemOffer)
        if let index = lines.firstIndex(where: { $0.item.id == item.id }) {
            lines[index].quantity = min(limit, lines[index].quantity + quantity)
            lines[index].offer = itemOffer
        } else {
            lines.append(BasketLine(item: item, quantity: min(limit, quantity), offer: itemOffer))
        }
    }

    /// The most of an item the basket allows: 20, or fewer when its offer says "Only N left"
    /// (the same limit as Review order). At least 1, so the stepper always has a range.
    static func limit(offer: Offer?) -> Int {
        max(1, min(Self.maxQuantity, offer?.quantityLeft ?? Self.maxQuantity))
    }

    /// The first line asking for more than its offer has left, if any, in the customer's words.
    var stockProblem: String? {
        for line in lines {
            guard let left = line.offer?.quantityLeft, line.quantity > left else { continue }
            return left == 0 ? AppText.string("\(line.item.name) has sold out. Remove it to continue.")
                             : AppText.string("Only \(left) \(line.item.name) left. Lower the quantity to continue.")
        }
        return nil
    }

    func setQuantity(_ quantity: Int, for item: MenuItem) {
        guard let index = lines.firstIndex(where: { $0.item.id == item.id }) else { return }
        if quantity <= 0 {
            lines.remove(at: index)
        } else {
            lines[index].quantity = min(Self.limit(offer: lines[index].offer), quantity)
        }
    }

    func remove(_ item: MenuItem) {
        lines.removeAll { $0.item.id == item.id }
    }

    func clear() {
        lines.removeAll()
    }
}

// MARK: - Order lines for F03

extension OrderLine {
    /// A basket line as F03 stores it: a copy of the item's name, picture and prices,
    /// so an old order still reads correctly if the menu changes.
    init(item: MenuItem, quantity: Int, unitPrice: Double) {
        self.init(itemID: item.id, name: item.name, symbol: item.symbol,
                  quantity: quantity, listPrice: item.price, unitPrice: unitPrice)
    }
}
