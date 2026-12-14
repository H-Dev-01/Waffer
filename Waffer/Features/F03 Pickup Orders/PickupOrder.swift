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

/// A voucher from the customer's wallet (won in F04 – Mini-Game and Rewards).
struct Voucher: Identifiable, Hashable {
    let id: UUID
    var title: String
    var amount: Double

    init(id: UUID = UUID(), title: String, amount: Double) {
        self.id = id
        self.title = title
        self.amount = amount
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
    var status: OrderStatus
    var rejectionReason: String?
    var voucherReturned = false

    var business: Business { offer.business }
    var itemLine: String { "\(quantity) × \(offer.itemName)" }
    var pickupTimeText: String { pickupTime.formatted(date: .abbreviated, time: .shortened) }

    /// Cancelling is only possible before the seller accepts (screen 3.5, element 6).
    var canCancel: Bool { status == .placed }
}
