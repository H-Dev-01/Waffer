//
//  Offer.swift
//  Waffer
//
//  Minimal shared models for businesses and offers.
//  F01 (Ali Khalifa) owns the full offer model; F03 and F08 only rely on
//  the fields below, so they can be merged into F01's model later.
//

import Foundation

struct Business: Identifiable, Hashable {
    let id: UUID
    var name: String
    var category: String
    var address: String
    var latitude: Double
    var longitude: Double

    init(id: UUID = UUID(), name: String, category: String, address: String,
         latitude: Double, longitude: Double) {
        self.id = id
        self.name = name
        self.category = category
        self.address = address
        self.latitude = latitude
        self.longitude = longitude
    }
}

struct Offer: Identifiable, Hashable {
    let id: UUID
    var title: String
    var itemName: String
    var business: Business
    var originalPrice: Double      // price of one item before the offer
    var discountPercent: Int       // e.g. 20 for "20% off"
    var endsAt: Date
    var symbol: String             // SF Symbol used as a placeholder photo
    var pickupAvailable: Bool

    init(id: UUID = UUID(), title: String, itemName: String, business: Business,
         originalPrice: Double, discountPercent: Int, endsAt: Date,
         symbol: String = "takeoutbag.and.cup.and.straw", pickupAvailable: Bool = true) {
        self.id = id
        self.title = title
        self.itemName = itemName
        self.business = business
        self.originalPrice = originalPrice
        self.discountPercent = discountPercent
        self.endsAt = endsAt
        self.symbol = symbol
        self.pickupAvailable = pickupAvailable
    }

    var offerPrice: Double { originalPrice * Double(100 - discountPercent) / 100 }

    func isExpired(at now: Date = .now) -> Bool { endsAt <= now }

    /// Ending within the next 24 hours (and not already expired).
    func isEndingSoon(at now: Date = .now) -> Bool {
        !isExpired(at: now) && endsAt.timeIntervalSince(now) <= 24 * 60 * 60
    }

    /// "Ends in 5 hours", "Ends in 2 days", "Expired 15 Nov".
    func expiryText(at now: Date = .now) -> String {
        if isExpired(at: now) {
            return "Expired " + endsAt.formatted(.dateTime.day().month(.abbreviated))
        }
        let seconds = endsAt.timeIntervalSince(now)
        let hours = Int(seconds / 3600)
        if hours < 1 {
            let minutes = max(1, Int(seconds / 60))
            return "Ends in \(minutes) min"
        }
        if hours < 24 { return "Ends in \(hours) hour\(hours == 1 ? "" : "s")" }
        let days = Int((seconds / 86_400).rounded(.up))
        return "Ends in \(days) day\(days == 1 ? "" : "s")"
    }
}
