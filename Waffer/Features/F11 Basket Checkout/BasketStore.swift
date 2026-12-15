//
//  BasketStore.swift
//  Waffer
//
//  F11 – Basket and Checkout
//  Figma: Basket & checkout · F11 (Basket, Checkout, BenefitPay confirm, Order confirmed)
//  Developer: Hussain Mohammed (202402183)
//
//  One basket per home business: items from a different business start a new
//  basket. Today's offer is applied to the item it names (e.g. 20% off the
//  machboos tray), and checkout turns the basket into an order for the seller's
//  queue (F09).
//

import Foundation
import Observation

struct BasketLine: Identifiable, Hashable {
    var id: UUID { item.id }
    let item: MenuItem
    var quantity: Int
}

@Observable
final class BasketStore {
    private(set) var lines: [BasketLine] = []
    /// Today's offer for the basket's business, set when items are added.
    private(set) var offer: Offer?

    static let deliveryFee = 1.000
    static let maxQuantity = 20

    var business: Business? { lines.first?.item.business }
    var isEmpty: Bool { lines.isEmpty }
    var itemCount: Int { lines.reduce(0) { $0 + $1.quantity } }

    // MARK: Prices

    /// Whether today's offer applies to this item.
    func offerApplies(to item: MenuItem) -> Bool {
        guard let offer, !offer.isExpired(), offer.business.id == item.business.id else { return false }
        return offer.itemName.localizedCaseInsensitiveCompare(item.name) == .orderedSame
    }

    /// Price of one item after today's offer.
    func unitPrice(_ item: MenuItem) -> Double {
        guard offerApplies(to: item), let offer else { return item.price }
        return item.price * Double(100 - offer.discountPercent) / 100
    }

    var subtotal: Double { lines.reduce(0) { $0 + $1.item.price * Double($1.quantity) } }
    var total: Double { lines.reduce(0) { $0 + unitPrice($1.item) * Double($1.quantity) } }
    var offerDiscount: Double { subtotal - total }

    var orderLines: [OrderLine] {
        lines.map { OrderLine(item: $0.item, quantity: $0.quantity, unitPrice: unitPrice($0.item)) }
    }

    func quantity(of item: MenuItem) -> Int { lines.first { $0.item.id == item.id }?.quantity ?? 0 }

    /// True when adding this item would replace a basket from another business.
    func wouldReplaceBasket(with item: MenuItem) -> Bool {
        guard let business else { return false }
        return business.id != item.business.id
    }

    // MARK: Changes

    func add(_ item: MenuItem, quantity: Int, offer: Offer?) {
        if wouldReplaceBasket(with: item) { lines.removeAll() }
        self.offer = offer
        if let index = lines.firstIndex(where: { $0.item.id == item.id }) {
            lines[index].quantity = min(Self.maxQuantity, lines[index].quantity + quantity)
        } else {
            lines.append(BasketLine(item: item, quantity: min(Self.maxQuantity, quantity)))
        }
    }

    func setQuantity(_ quantity: Int, for item: MenuItem) {
        guard let index = lines.firstIndex(where: { $0.item.id == item.id }) else { return }
        if quantity <= 0 {
            lines.remove(at: index)
        } else {
            lines[index].quantity = min(Self.maxQuantity, quantity)
        }
    }

    func remove(_ item: MenuItem) {
        lines.removeAll { $0.item.id == item.id }
    }

    func clear() {
        lines.removeAll()
        offer = nil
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
