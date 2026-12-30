//
//  PickupOrder.swift
//  Waffer
//
//  F03 – Customer Pickup Order Placement and Status
//  Developer: Husain Jaafar (202303186) · Tester: Abbas Naser (202300580)
//
//  Data types for a pickup order. Status names are shared with F09
//  (merchant order queue): Placed -> Accepted -> Ready -> Collected, or Rejected.
//

import SwiftUI

enum OrderStatus: String, CaseIterable, Hashable {
    case placed = "Placed"
    case accepted = "Accepted"
    case ready = "Ready"
    case collected = "Collected"
    case rejected = "Rejected"
    case cancelled = "Cancelled"

    /// The four steps of the status timeline (screen 3.5).
    static let timeline: [OrderStatus] = [.placed, .accepted, .ready, .collected]

    var isActive: Bool { self == .placed || self == .accepted || self == .ready }

    /// Allowed status changes (review fix): Placed → Accepted, Rejected or Cancelled;
    /// Accepted → Ready or Rejected; Ready → Collected. Collected, Rejected and
    /// Cancelled are final.
    func canChange(to next: OrderStatus) -> Bool {
        switch (self, next) {
        case (.placed, .accepted), (.placed, .rejected), (.placed, .cancelled),
             (.accepted, .ready), (.accepted, .rejected),
             (.ready, .collected):
            true
        default:
            false
        }
    }

    /// Badge colours from the My Orders screen in the final prototype.
    var badgeForeground: Color {
        switch self {
        case .placed: WafferTheme.gold
        case .accepted: WafferTheme.green
        case .ready, .rejected: WafferTheme.red
        case .collected, .cancelled: WafferTheme.muted
        }
    }

    var badgeBackground: Color {
        switch self {
        case .placed: WafferTheme.goldSoft
        case .accepted: WafferTheme.greenSoft
        case .ready, .rejected: WafferTheme.redSoft
        case .collected, .cancelled: WafferTheme.beige
        }
    }

    var symbol: String {
        switch self {
        case .placed: "paperplane.fill"
        case .accepted: "checkmark"
        case .ready: "bag.fill"
        case .collected: "hand.thumbsup.fill"
        case .rejected, .cancelled: "xmark"
        }
    }

    var explanation: String {
        switch self {
        case .placed: AppText.string("Waiting for the seller to accept your order.")
        case .accepted: AppText.string("The seller is preparing your order.")
        case .ready: AppText.string("Your order is ready. Show your pickup code at the door.")
        case .collected: AppText.string("Collected. Enjoy!")
        case .rejected: AppText.string("The seller couldn't take this order.")
        case .cancelled: AppText.string("You cancelled this order.")
        }
    }
}

struct PickupSlot: Identifiable, Hashable {
    var id: Date { time }
    let time: Date
    var isFull: Bool

    var label: String { AppText.time(time) }

    /// A slot is the same slot whether or not it has filled up since it was picked,
    /// so equality and hashing use the time only (review fix).
    static func == (lhs: PickupSlot, rhs: PickupSlot) -> Bool { lhs.time == rhs.time }
    func hash(into hasher: inout Hasher) { hasher.combine(time) }
}

/// A voucher from the customer's wallet, won or redeemed in F04 (Mini-Game and Rewards).
/// A voucher can be limited to one business, a minimum order and an expiry date.
/// The F04 and F09 features read `code` and `campaignID`.
struct Voucher: Identifiable, Hashable {
    let id: UUID
    var title: String
    /// BD taken off the order.
    var amount: Double
    /// The business it can be used at; nil means any home business.
    var businessID: UUID?
    var businessName: String?
    /// Shown as text and as a QR code at pickup (F04 screen 4.4, F09 screen 9.4).
    var code: String
    var expiresAt: Date?
    /// The F10 campaign it was won in, so F09 can count it as used when the order is collected.
    var campaignID: UUID?
    /// The smallest order it applies to, after the offer's discount; 0 means no minimum.
    var minimumOrder: Double

    init(id: UUID = UUID(), title: String, amount: Double,
         businessID: UUID? = nil, businessName: String? = nil,
         code: String = Voucher.makeCode(), expiresAt: Date? = nil,
         campaignID: UUID? = nil, minimumOrder: Double = 0) {
        self.id = id
        self.title = title
        self.amount = amount
        self.businessID = businessID
        self.businessName = businessName
        self.code = code
        self.expiresAt = expiresAt
        self.campaignID = campaignID
        self.minimumOrder = minimumOrder
    }

    /// "WFR-" and six characters that can't be confused when read aloud (no 0/O, 1/I).
    static func makeCode() -> String {
        let characters = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
        return "WFR-" + String((0..<6).map { _ in characters.randomElement()! })
    }

    /// BD as whole fils (1 BD = 1,000 fils).
    private static func fils(_ amount: Double) -> Int { Int((amount * 1000).rounded()) }

    func isExpired(at now: Date = .now) -> Bool { expiresAt.map { $0 <= now } ?? false }

    /// Why the voucher can't be used on this order, or nil when it can.
    /// `orderAmount` is the price after the offer's discount, before the voucher.
    func issue(for offer: Offer, orderAmount: Double, now: Date = .now) -> VoucherIssue? {
        if isExpired(at: now) { return .expired }
        if let businessID, businessID != offer.business.id {
            return .otherBusiness(businessName ?? AppText.string("another business"))
        }
        // Compared in whole fils, so BD 5.000 made of several prices still counts as 5.000.
        if Self.fils(orderAmount) < Self.fils(minimumOrder) { return .belowMinimum(minimumOrder) }
        return nil
    }
}

/// The reason a wallet voucher doesn't apply to an order (screen 3.1, element 6).
/// `nonisolated` so its Equatable conformance and `message` can be used anywhere, including
/// `PlaceOrderError.recoverySuggestion` (Swift 6 warning seen in Abbas's #76 test build).
nonisolated enum VoucherIssue: Hashable {
    case expired
    case otherBusiness(String)
    case belowMinimum(Double)

    var message: String {
        switch self {
        case .expired: AppText.string("This voucher has expired.")
        case .otherBusiness(let name): AppText.string("Only for orders from \(name).")
        // Same format as `Double.bd` ("BD 5.000"), written out because `bd` is main-actor.
        case .belowMinimum(let amount):
            AppText.string("For orders of BD \(amount.formatted(.number.precision(.fractionLength(3)).locale(Locale(identifier: "en")))) or more.")
        }
    }
}

/// Prices for one order, shown in the price summary (screen 3.1, element 7).
struct PriceSummary: Hashable {
    let subtotal: Double
    let offerDiscount: Double
    let voucherDiscount: Double
    /// Only basket orders delivered to the customer have a fee (F11). Pickup orders: 0.
    var deliveryFee: Double = 0

    /// Price of the food after discounts, without the delivery fee.
    var itemsTotal: Double { max(0, subtotal - offerDiscount - voucherDiscount) }
    var total: Double { itemsTotal + deliveryFee }

    /// Waffer points earned when the order is collected: 10 points per BD 1.
    /// The delivery fee doesn't earn points.
    var points: Int { Int((itemsTotal * 10).rounded()) }

    init(offer: Offer, quantity: Int, voucher: Voucher?) {
        subtotal = offer.originalPrice * Double(quantity)
        // The seller's exact offer price, not the rounded percent: an offer of 7.000 → 5.000
        // is "29% off", which would give 4.970 (Abbas's F03 test on #84). Sample offers
        // without an exact price still get theirs from the percent (`Offer.offerPrice`).
        offerDiscount = max(0, offer.originalPrice - offer.offerPrice) * Double(quantity)
        voucherDiscount = min(voucher?.amount ?? 0, subtotal - offerDiscount)
    }

    /// Prices as saved with an order (BE-4), so a stored order shows exactly what was charged.
    init(subtotal: Double, offerDiscount: Double, voucherDiscount: Double, deliveryFee: Double = 0) {
        self.subtotal = subtotal
        self.offerDiscount = offerDiscount
        self.voucherDiscount = voucherDiscount
        self.deliveryFee = deliveryFee
    }

    /// Prices for a basket order (F11): list prices, what today's offer took off, and the fee.
    init(lines: [OrderLine], deliveryFee: Double) {
        subtotal = lines.reduce(0) { $0 + $1.listPrice * Double($1.quantity) }
        offerDiscount = lines.reduce(0) { $0 + $1.discount }
        voucherDiscount = 0
        self.deliveryFee = max(0, deliveryFee)
    }
}

// MARK: Basket orders (F11 – Hussain Mohammed)

/// One item in a basket order. It keeps a copy of the item's name, photo and prices, so
/// the order still shows what was bought if the business later changes its menu.
struct OrderLine: Identifiable, Hashable {
    let id: UUID
    let itemID: UUID
    let name: String
    let symbol: String
    let quantity: Int
    /// Price of one item before today's offer.
    let listPrice: Double
    /// Price of one item paid by the customer (after today's offer, when it applies).
    let unitPrice: Double

    init(id: UUID = UUID(), itemID: UUID, name: String, symbol: String = "takeoutbag.and.cup.and.straw",
         quantity: Int, listPrice: Double, unitPrice: Double? = nil) {
        self.id = id
        self.itemID = itemID
        self.name = name
        self.symbol = symbol
        // 0 stays 0: `placeBasketOrder` leaves such a line out rather than charging it as 1.
        self.quantity = max(0, quantity)
        self.listPrice = listPrice
        self.unitPrice = min(unitPrice ?? listPrice, listPrice)
    }

    var total: Double { unitPrice * Double(quantity) }
    var discount: Double { (listPrice - unitPrice) * Double(quantity) }
    var text: String { "\(quantity) × \(name)" }
}

/// How the customer gets the order. Offer orders (screen 3.1) are always pickup.
enum OrderFulfilment: String, Hashable {
    case pickup
    case delivery
}

/// How the customer pays. Offer orders (screen 3.1) are paid in cash at pickup.
enum PaymentMethod: String, Hashable {
    case cash
    case benefitPay
}

struct PickupOrder: Identifiable, Hashable {
    let id: UUID
    var number: String          // e.g. "W-1042", shown as "Order #W-1042"; live, given by Firestore
    let pickupCode: String      // 4 digits, shown to the seller at handover
    /// The offer the order was placed from. A basket order (F11) stores today's offer, or a
    /// reference offer with no discount, only for its business and photo: its discount comes
    /// from the lines (`price.offerDiscount`), so don't show `offer.discountPercent` for it.
    let offer: Offer
    let quantity: Int
    let pickupTime: Date
    let voucher: Voucher?
    let price: PriceSummary
    let placedAt: Date
    /// The name the seller sees in the order queue (F09 screens 9.2 and 9.3).
    var customerName: String = PickupOrder.defaultCustomerName
    var status: OrderStatus
    /// When the status last changed, for sorting the seller's Done list (F09 screen 9.2).
    var statusUpdatedAt: Date?
    var rejectionReason: String?
    var voucherReturned = false
    /// Items of a basket order (F11). Empty for an offer order, which has one item: `offer.itemName`.
    var lines: [OrderLine] = []
    var fulfilment: OrderFulfilment = .pickup
    /// Where a delivery goes. Nil for pickup orders.
    var deliveryAddress: String?
    var payment: PaymentMethod = .cash
    /// True for orders the customer placed in the app, false for the sample orders.
    /// Privacy › Download my data exports only these (AUTH, #77).
    var placedByCurrentUser = false
    /// The customer's account (users/{uid}) once the order is saved in Firestore (BE-4).
    /// Nil for sample orders and in demo mode.
    var customerUID: String?

    /// `nonisolated` so it can be a default argument of the `async` placeOrder (BE-4).
    nonisolated static let defaultCustomerName = "Waffer customer"

    var business: Business { offer.business }
    var isBasketOrder: Bool { !lines.isEmpty }
    var isDelivery: Bool { fulfilment == .delivery }
    /// Paid in the app with BenefitPay, so nothing is due at pickup or delivery.
    var isPaid: Bool { payment == .benefitPay }
    var itemCount: Int { isBasketOrder ? lines.reduce(0) { $0 + $1.quantity } : quantity }
    /// "2 × Chicken machboos tray", or for a basket "2 × Machboos tray, 1 × Luqaimat".
    var itemLine: String {
        isBasketOrder ? lines.map(\.text).joined(separator: ", ") : "\(quantity) × \(offer.itemName)"
    }
    var itemsLabel: String { itemCount == 1 ? "Item" : "Items" }
    var fulfilmentLabel: String { isDelivery ? "Delivery" : "Pickup" }
    /// Label for the amount row: what the customer still has to pay, and where.
    var paymentLabel: String {
        if isPaid { return "Paid with BenefitPay" }
        return isDelivery ? "Pay on delivery" : "Pay at pickup"
    }

    /// The status line on Order Status. A delivery gets delivery wording instead of pickup wording.
    var statusExplanation: String {
        guard isDelivery else { return status.explanation }
        switch status {
        case .ready: return AppText.string("On its way. Give your delivery code to the driver.")
        case .collected: return AppText.string("Delivered. Enjoy!")
        default: return status.explanation
        }
    }

    /// Label for the points row on Order Placed (screen 3.3).
    var pointsLabel: String { isDelivery ? "Points on delivery" : "Points on collection" }

    /// What happens to the money when the order is cancelled or rejected. An order paid
    /// with BenefitPay is refunded; a cash order was never charged.
    var refundNote: String {
        isPaid ? AppText.string("Your BenefitPay payment of \(price.total.bd) will be refunded.")
               : AppText.string("Nothing was charged.")
    }

    /// Cancelling is only possible before the seller accepts (screen 3.5, element 6).
    var canCancel: Bool { status == .placed }
}
