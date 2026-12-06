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
        case .placed: "Waiting for the seller to accept your order."
        case .accepted: "The seller is preparing your order."
        case .ready: "Your order is ready. Show your pickup code at the door."
        case .collected: "Collected. Enjoy!"
        case .rejected: "The seller couldn't take this order."
        case .cancelled: "You cancelled this order."
        }
    }
}

struct PickupSlot: Identifiable, Hashable {
    var id: Date { time }
    let time: Date
    var isFull: Bool

    var label: String { time.formatted(date: .omitted, time: .shortened) }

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
            return .otherBusiness(businessName ?? "another business")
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
        case .expired: "This voucher has expired."
        case .otherBusiness(let name): "Only for orders from \(name)."
        // Same format as `Double.bd` ("BD 5.000"), written out because `bd` is main-actor.
        case .belowMinimum(let amount):
            "For orders of BD \(amount.formatted(.number.precision(.fractionLength(3)))) or more."
        }
    }
}

/// Prices for one order, shown in the price summary (screen 3.1, element 7).
struct PriceSummary: Hashable {
    let subtotal: Double
    let offerDiscount: Double
    let voucherDiscount: Double

    var total: Double { max(0, subtotal - offerDiscount - voucherDiscount) }

    /// Waffer points earned when the order is collected: 10 points per BD 1.
    var points: Int { Int((total * 10).rounded()) }

    init(offer: Offer, quantity: Int, voucher: Voucher?) {
        subtotal = offer.originalPrice * Double(quantity)
        offerDiscount = subtotal * Double(offer.discountPercent) / 100
        voucherDiscount = min(voucher?.amount ?? 0, subtotal - offerDiscount)
    }
}

struct PickupOrder: Identifiable, Hashable {
    let id: UUID
    let number: String          // e.g. "W-1042", shown as "Order #W-1042"
    let pickupCode: String      // 4 digits, shown to the seller at handover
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

    static let defaultCustomerName = "Waffer customer"

    var business: Business { offer.business }
    var itemLine: String { "\(quantity) × \(offer.itemName)" }
    var pickupTimeText: String { pickupTime.formatted(date: .abbreviated, time: .shortened) }

    /// Cancelling is only possible before the seller accepts (screen 3.5, element 6).
    var canCancel: Bool { status == .placed }
}
