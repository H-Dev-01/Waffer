//
//  Records.swift
//  Waffer
//
//  How the shared models are stored in Firestore (BE-0). A record holds plain
//  values only (strings, numbers, dates), so it is easy to read in the Firebase
//  console and safe to encode. The document id is the model's id.
//
//  Feature-only data (reels, campaigns, posts, applications, reports) gets its
//  record in that feature's own backend card, in the feature's folder.
//

import Foundation

// MARK: - users/{uid}

nonisolated struct UserRecord: Codable, Sendable {
    nonisolated enum Role: String, Codable, Sendable { case customer, seller, staff }

    var firstName: String
    var lastName: String
    var email: String
    var phone: String?
    var role: Role
    /// BusinessCategory raw values the customer picked in onboarding.
    var interests: [String]
    /// Area.id, e.g. "muharraq".
    var areaID: String?
    var points: Int
    var photoURL: String?
    var createdAt: Date

    // Rewards (F04, saved by BE-5 – Abbas Naser). nil means the user has no rewards yet.
    // Written field by field with `updateData` (and `FieldValue.increment` for `points`),
    // never by saving a whole UserRecord.

    /// Every point ever earned. The tier uses it, so spending points doesn't lower it.
    var lifetimePoints: Int? = nil
    /// Check-ins in the current 7-day run.
    var checkInStreak: Int? = nil
    /// The last daily check-in.
    var lastCheckIn: Date? = nil
    /// Promo codes already used, e.g. "WAFFER50".
    var usedPromoCodes: [String]? = nil

    init(firstName: String, lastName: String, email: String, phone: String? = nil,
         role: Role = .customer, interests: [String] = [], areaID: String? = nil,
         points: Int = 0, photoURL: String? = nil, createdAt: Date = .now) {
        self.firstName = firstName
        self.lastName = lastName
        self.email = email
        self.phone = phone
        self.role = role
        self.interests = interests
        self.areaID = areaID
        self.points = points
        self.photoURL = photoURL
        self.createdAt = createdAt
    }
}

// MARK: - businesses/{id}

nonisolated struct BusinessRecord: Codable, Sendable {
    var name: String
    var owner: String
    /// The seller's account (users/{uid}); empty for sample businesses until BE-1.
    var ownerUID: String?
    /// BusinessCategory raw value, e.g. "Home food".
    var category: String
    /// Area.id, e.g. "muharraq".
    var areaID: String
    var address: String
    var latitude: Double
    var longitude: Double
    var sinceYear: Int
    var rating: Double
    var reviewCount: Int
    var isRegistered: Bool
    /// Fulfilment raw values, e.g. ["Pickup", "Delivery"].
    var fulfilment: [String]
    /// The seller's "Accepting pickup orders" switch (F09, screen 9.1).
    var isTakingOrders: Bool
    var symbol: String
    var photoURL: String?

    // Pickup settings (F09, screen 9.5), saved by the seller's phone in BE-5. nil until
    // the seller saves them; the business then uses the demo pickup times. The pickup
    // address and map pin are `address`, `latitude` and `longitude` above, so the map
    // (F06) and the business page follow the seller's changes.

    /// Opening hours, one entry per group of days.
    var openingHours: [OpeningHoursRecord]? = nil
    /// Minutes between pickup times: 15, 30, 45 or 60.
    var slotLengthMinutes: Int? = nil
    /// Orders one pickup time can take. Replaces `OrderStore.demoSlotCapacity` once set.
    var maxOrdersPerSlot: Int? = nil
}

/// One group of opening hours (F09 `OpeningHours`), times in minutes after midnight.
nonisolated struct OpeningHoursRecord: Codable, Sendable, Hashable {
    var id: String
    /// e.g. "Sat – Thu".
    var title: String
    /// Calendar weekday numbers: 1 = Sunday … 7 = Saturday.
    var weekdays: [Int]
    var isOpen: Bool
    /// e.g. 600 = 10:00 AM.
    var opensAt: Int
    /// e.g. 1380 = 11:00 PM; 0 = midnight.
    var closesAt: Int
}

/// The app models are main-actor types, so converting to and from them happens on the main actor.
@MainActor
extension BusinessRecord {
    init(_ business: Business, ownerUID: String? = nil, photoURL: String? = nil) {
        self.init(name: business.name, owner: business.owner, ownerUID: ownerUID,
                  category: business.category.rawValue, areaID: business.area.id,
                  address: business.address, latitude: business.latitude, longitude: business.longitude,
                  sinceYear: business.sinceYear, rating: business.rating, reviewCount: business.reviewCount,
                  isRegistered: business.isRegistered,
                  fulfilment: business.fulfilment.map(\.rawValue).sorted(),
                  isTakingOrders: business.isTakingOrders, symbol: business.symbol, photoURL: photoURL)
    }

    /// The app model for this record. `nil` when the id, category or area is not one the app knows.
    func business(id documentID: String) -> Business? {
        guard let id = UUID(uuidString: documentID),
              let category = BusinessCategory(rawValue: category),
              let area = Area.all.first(where: { $0.id == areaID }) else { return nil }
        return Business(id: id, name: name, owner: owner, category: category, area: area,
                        address: address, latitude: latitude, longitude: longitude,
                        sinceYear: sinceYear, rating: rating, reviewCount: reviewCount,
                        isRegistered: isRegistered,
                        fulfilment: Set(fulfilment.compactMap(Fulfilment.init(rawValue:))),
                        isTakingOrders: isTakingOrders, symbol: symbol)
    }
}

// MARK: - businesses/{id}/menu/{itemID}

nonisolated struct MenuItemRecord: Codable, Sendable {
    var name: String
    var price: Double
    var details: String
    var symbol: String
    var photoURL: String?
}

/// The app models are main-actor types, so converting to and from them happens on the main actor.
@MainActor
extension MenuItemRecord {
    init(_ item: MenuItem, photoURL: String? = nil) {
        self.init(name: item.name, price: item.price, details: item.details,
                  symbol: item.symbol, photoURL: photoURL)
    }

    func menuItem(id documentID: String, business: Business) -> MenuItem? {
        guard let id = UUID(uuidString: documentID) else { return nil }
        return MenuItem(id: id, name: name, price: price, business: business, details: details, symbol: symbol)
    }
}

// MARK: - offers/{id}

nonisolated struct OfferRecord: Codable, Sendable {
    /// Admin review (F07): only approved offers are shown to customers.
    nonisolated enum Status: String, Codable, Sendable { case pending, approved, rejected }

    var title: String
    var itemName: String
    /// businesses/{id}
    var businessID: String
    var originalPrice: Double
    var discountPercent: Int
    var exactOfferPrice: Double?
    /// Missing on documents saved before the field existed, which means same day.
    var noticeDays: Int?
    var endsAt: Date
    var symbol: String
    var pickupAvailable: Bool
    var badge: String
    var terms: String
    var quantityLeft: Int?
    var featuredTag: String?
    var status: Status
    var photoURL: String?
    /// Missing on documents saved before the field existed, which means it started on approval.
    var startsAt: Date?
    var createdAt: Date
}

/// The app models are main-actor types, so converting to and from them happens on the main actor.
@MainActor
extension OfferRecord {
    init(_ offer: Offer, photoURL: String? = nil, createdAt: Date = .now) {
        self.init(title: offer.title, itemName: offer.itemName, businessID: offer.business.id.uuidString,
                  originalPrice: offer.originalPrice, discountPercent: offer.discountPercent,
                  exactOfferPrice: offer.exactOfferPrice,
                  noticeDays: offer.noticeDays > 0 ? offer.noticeDays : nil, endsAt: offer.endsAt, symbol: offer.symbol,
                  pickupAvailable: offer.pickupAvailable, badge: offer.badge, terms: offer.terms,
                  quantityLeft: offer.quantityLeft, featuredTag: offer.featuredTag,
                  status: offer.isApproved ? .approved : .pending, photoURL: photoURL,
                  startsAt: offer.startsAt, createdAt: createdAt)
    }

    /// The app model for this record, with its business already loaded.
    func offer(id documentID: String, business: Business) -> Offer? {
        guard let id = UUID(uuidString: documentID) else { return nil }
        return Offer(id: id, title: title, itemName: itemName, business: business,
                     originalPrice: originalPrice, discountPercent: discountPercent,
                     startsAt: startsAt, endsAt: endsAt,
                     symbol: symbol, pickupAvailable: pickupAvailable, badge: badge, terms: terms,
                     quantityLeft: quantityLeft, featuredTag: featuredTag,
                     isApproved: status == .approved, exactOfferPrice: exactOfferPrice,
                     noticeDays: noticeDays ?? 0)
    }
}
