//
//  OrderRecords.swift
//  Waffer
//
//  F03 – Customer Pickup Order Placement and Status · BE-4
//  Developer: Husain Jaafar (202303186)
//
//  How orders, vouchers and pickup-slot bookings are stored in Firestore.
//  An order keeps a copy of its offer and business, so it always shows what was
//  ordered, even if the seller later changes or removes the offer.
//
//  Used by F09 (seller order queue, BE-5 – Abbas Naser):
//  • orders/{orderID}: `businessID` to find a seller's orders, `status` uses the
//    OrderStatus names ("Placed", "Accepted", "Ready", "Collected", "Rejected",
//    "Cancelled"), `pickupCode` and `points` for the handover.
//  • users/{uid}/vouchers/{voucherID}: the customer's wallet (F04 prizes go here).
//

import Foundation

// MARK: - orders/{orderID}

/// Rounds an amount to whole fils (3 decimals), so a stored price reads 1.2, not
/// 1.2000000000000002 (6.000 × 20% worked out in binary).
nonisolated func roundedToFils(_ amount: Double) -> Double { (amount * 1000).rounded() / 1000 }

nonisolated struct OrderRecord: Codable, Sendable {
    var number: String
    var pickupCode: String
    /// users/{uid} of the customer who placed it.
    var customerUID: String
    var customerName: String
    /// businesses/{id}, to find a seller's orders.
    var businessID: String
    var business: BusinessRecord
    /// offers/{id} the order was placed from (or a reference offer for a basket).
    var offerID: String
    var offer: OfferRecord
    var quantity: Int
    var pickupTime: Date
    var voucherID: String?
    var voucher: VoucherRecord?
    var subtotal: Double
    var offerDiscount: Double
    var voucherDiscount: Double
    var deliveryFee: Double
    var total: Double
    /// Points the customer earns when the order is collected (F04 adds them at handover).
    var points: Int
    var placedAt: Date
    /// OrderStatus raw value, e.g. "Placed".
    var status: String
    var statusUpdatedAt: Date?
    var rejectionReason: String?
    /// True once a rejected or cancelled order's voucher is back in the customer's wallet.
    var voucherReturned: Bool
    var lines: [OrderLineRecord]
    /// OrderFulfilment raw value: "pickup" or "delivery".
    var fulfilment: String
    var deliveryAddress: String?
    /// PaymentMethod raw value: "cash" or "benefitPay".
    var payment: String
}

nonisolated struct OrderLineRecord: Codable, Sendable {
    var id: String
    var itemID: String
    var name: String
    var symbol: String
    var quantity: Int
    var listPrice: Double
    var unitPrice: Double
}

/// The app models are main-actor types, so converting to and from them happens on the main actor.
@MainActor
extension OrderRecord {
    init(_ order: PickupOrder, customerUID: String) {
        self.init(number: order.number, pickupCode: order.pickupCode,
                  customerUID: customerUID, customerName: order.customerName,
                  businessID: order.business.id.uuidString, business: BusinessRecord(order.business),
                  offerID: order.offer.id.uuidString, offer: OfferRecord(order.offer),
                  quantity: order.quantity, pickupTime: order.pickupTime,
                  voucherID: order.voucher?.id.uuidString, voucher: order.voucher.map(VoucherRecord.init),
                  subtotal: roundedToFils(order.price.subtotal), offerDiscount: roundedToFils(order.price.offerDiscount),
                  voucherDiscount: roundedToFils(order.price.voucherDiscount), deliveryFee: roundedToFils(order.price.deliveryFee),
                  total: roundedToFils(order.price.total), points: order.price.points,
                  placedAt: order.placedAt, status: order.status.rawValue,
                  statusUpdatedAt: order.statusUpdatedAt, rejectionReason: order.rejectionReason,
                  voucherReturned: order.voucherReturned,
                  lines: order.lines.map(OrderLineRecord.init),
                  fulfilment: order.fulfilment.rawValue, deliveryAddress: order.deliveryAddress,
                  payment: order.payment.rawValue)
    }

    /// The app model, or nil when the record can't be read (unknown status, business or ids).
    /// `currentUID` marks the signed-in customer's own orders.
    func order(id documentID: String, currentUID: String?) -> PickupOrder? {
        guard let id = UUID(uuidString: documentID),
              let status = OrderStatus(rawValue: status),
              let business = business.business(id: businessID),
              let offer = offer.offer(id: offerID, business: business) else { return nil }
        let voucher: Voucher? = if let voucherID, let record = self.voucher {
            record.voucher(id: voucherID)
        } else {
            nil
        }
        var order = PickupOrder(
            id: id, number: number, pickupCode: pickupCode, offer: offer, quantity: quantity,
            pickupTime: pickupTime, voucher: voucher,
            price: PriceSummary(subtotal: subtotal, offerDiscount: offerDiscount,
                                voucherDiscount: voucherDiscount, deliveryFee: deliveryFee),
            placedAt: placedAt, customerName: customerName, status: status)
        order.statusUpdatedAt = statusUpdatedAt
        order.rejectionReason = rejectionReason
        order.voucherReturned = voucherReturned
        order.lines = lines.compactMap { $0.line() }
        order.fulfilment = OrderFulfilment(rawValue: fulfilment) ?? .pickup
        order.deliveryAddress = deliveryAddress
        order.payment = PaymentMethod(rawValue: payment) ?? .cash
        order.customerUID = customerUID
        order.placedByCurrentUser = customerUID == currentUID
        return order
    }
}

@MainActor
extension OrderLineRecord {
    init(_ line: OrderLine) {
        self.init(id: line.id.uuidString, itemID: line.itemID.uuidString, name: line.name,
                  symbol: line.symbol, quantity: line.quantity,
                  listPrice: roundedToFils(line.listPrice), unitPrice: roundedToFils(line.unitPrice))
    }

    func line() -> OrderLine? {
        guard let id = UUID(uuidString: id), let itemID = UUID(uuidString: itemID) else { return nil }
        return OrderLine(id: id, itemID: itemID, name: name, symbol: symbol, quantity: quantity,
                         listPrice: listPrice, unitPrice: unitPrice)
    }
}

// MARK: - users/{uid}/vouchers/{voucherID}

nonisolated struct VoucherRecord: Codable, Sendable {
    var title: String
    var amount: Double
    var businessID: String?
    var businessName: String?
    var code: String
    var expiresAt: Date?
    var campaignID: String?
    var minimumOrder: Double
}

@MainActor
extension VoucherRecord {
    init(_ voucher: Voucher) {
        self.init(title: voucher.title, amount: voucher.amount,
                  businessID: voucher.businessID?.uuidString, businessName: voucher.businessName,
                  code: voucher.code, expiresAt: voucher.expiresAt,
                  campaignID: voucher.campaignID?.uuidString, minimumOrder: voucher.minimumOrder)
    }

    func voucher(id documentID: String) -> Voucher? {
        guard let id = UUID(uuidString: documentID) else { return nil }
        return Voucher(id: id, title: title, amount: amount,
                       businessID: businessID.flatMap(UUID.init(uuidString:)), businessName: businessName,
                       code: code, expiresAt: expiresAt,
                       campaignID: campaignID.flatMap(UUID.init(uuidString:)), minimumOrder: minimumOrder)
    }
}

// MARK: - businesses/{id}/slots/{epochSeconds}

/// How many pickup orders a pickup time has, across all customers. Rejected and
/// cancelled orders give their place back.
nonisolated struct SlotRecord: Codable, Sendable {
    var time: Date
    var booked: Int

    /// The document id and dictionary key for a pickup time: whole seconds since 1970.
    static func key(_ time: Date) -> String { String(Int(time.timeIntervalSince1970.rounded())) }
}
