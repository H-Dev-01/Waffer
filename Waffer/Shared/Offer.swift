//
//  Offer.swift
//  Waffer
//
//  Shared catalogue models: areas, home businesses, their offers and the
//  items they make. Owned by F01 (Ali Khalifa); used by F03, F06 and F08.
//

import Foundation
import CoreLocation

// MARK: - Category

enum BusinessCategory: String, CaseIterable, Identifiable, Hashable, Codable {
    case homeFood = "Home food"
    case sweets = "Sweets"
    case breakfast = "Breakfast"
    case bakhoor = "Bakhoor"
    case crafts = "Crafts"
    case henna = "Henna"

    var id: Self { self }

    var symbol: String {
        switch self {
        case .homeFood: "fork.knife"
        case .sweets: "birthday.cake"
        case .breakfast: "cup.and.saucer"
        case .bakhoor: "flame"
        case .crafts: "scissors"
        case .henna: "hand.raised"
        }
    }
}

// MARK: - Area

/// An area of Bahrain the customer can browse (Choose Area, screen 6.3).
struct Area: Identifiable, Hashable, Codable {
    let id: String
    let name: String
    let latitude: Double
    let longitude: Double

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    static let muharraq = Area(id: "muharraq", name: "Muharraq", latitude: 26.2572, longitude: 50.6119)
    static let riffa = Area(id: "riffa", name: "Riffa", latitude: 26.1300, longitude: 50.5550)
    static let isaTown = Area(id: "isa-town", name: "Isa Town", latitude: 26.1736, longitude: 50.5478)
    static let budaiya = Area(id: "budaiya", name: "Budaiya", latitude: 26.2180, longitude: 50.4510)
    static let sitra = Area(id: "sitra", name: "Sitra", latitude: 26.1547, longitude: 50.6206)
    static let juffair = Area(id: "juffair", name: "Juffair", latitude: 26.2154, longitude: 50.6034)
    static let saar = Area(id: "saar", name: "Saar", latitude: 26.1908, longitude: 50.4867)

    static let all: [Area] = [muharraq, riffa, isaTown, budaiya, sitra, juffair, saar]
}

// MARK: - Business

enum Fulfilment: String, CaseIterable, Hashable {
    case pickup = "Pickup"
    case delivery = "Delivery"
    case preOrder = "Pre-order"

    var symbol: String {
        switch self {
        case .pickup: "house"
        case .delivery: "paperplane"
        case .preOrder: "clock"
        }
    }
}

struct Business: Identifiable, Hashable {
    let id: UUID
    var name: String
    var owner: String
    var category: BusinessCategory
    var area: Area
    var address: String
    var latitude: Double
    var longitude: Double
    var sinceYear: Int
    var rating: Double
    var reviewCount: Int
    var isRegistered: Bool          // holds a valid home-business licence
    var fulfilment: Set<Fulfilment>
    var isTakingOrders: Bool
    var symbol: String              // placeholder artwork until real photos are added

    init(id: UUID = UUID(), name: String, owner: String, category: BusinessCategory, area: Area,
         address: String, latitude: Double, longitude: Double, sinceYear: Int = 2020,
         rating: Double = 4.7, reviewCount: Int = 120, isRegistered: Bool = true,
         fulfilment: Set<Fulfilment> = [.pickup], isTakingOrders: Bool = true, symbol: String? = nil) {
        self.id = id
        self.name = name
        self.owner = owner
        self.category = category
        self.area = area
        self.address = address
        self.latitude = latitude
        self.longitude = longitude
        self.sinceYear = sinceYear
        self.rating = rating
        self.reviewCount = reviewCount
        self.isRegistered = isRegistered
        self.fulfilment = fulfilment
        self.isTakingOrders = isTakingOrders
        self.symbol = symbol ?? category.symbol
    }

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var location: CLLocation { CLLocation(latitude: latitude, longitude: longitude) }

    /// "1.4k" style review count.
    var reviewCountText: String {
        reviewCount >= 1000
            ? (Double(reviewCount) / 1000).formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "en"))) + "k"
            : "\(reviewCount)"
    }

    var ratingText: String { rating.formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "en"))) }
}

// MARK: - Offer

struct Offer: Identifiable, Hashable {
    let id: UUID
    var title: String
    var itemName: String
    var business: Business
    var originalPrice: Double      // price of one item before the offer
    var discountPercent: Int       // e.g. 20 for "20% off"; used for "Biggest %" sorting
    /// The first moment customers see it: a seller can plan an offer for a later day (F05).
    /// nil when it starts as soon as it is approved.
    var startsAt: Date?
    var endsAt: Date
    var symbol: String             // SF Symbol used as a placeholder photo
    var pickupAvailable: Bool
    var badge: String              // "20% OFF", "FREE", "1+1"
    var terms: String
    var quantityLeft: Int?
    var featuredTag: String?       // shown on the Home banner, e.g. "FRESH TODAY"
    var isApproved: Bool           // only offers approved by an admin (F07) are shown
    /// The exact price a seller set (F05). When nil, the price comes from `discountPercent`.
    /// Keeps "BD 5.000" exact when the percent is rounded (7.000 → 5.000 is 28.57%).
    var exactOfferPrice: Double?
    /// Days ahead the order must be placed: 1 for "Order a day ahead". 0 means same day.
    var noticeDays: Int

    init(id: UUID = UUID(), title: String, itemName: String, business: Business,
         originalPrice: Double, discountPercent: Int, startsAt: Date? = nil, endsAt: Date,
         symbol: String = "takeoutbag.and.cup.and.straw", pickupAvailable: Bool = true,
         badge: String? = nil, terms: String = "", quantityLeft: Int? = nil,
         featuredTag: String? = nil, isApproved: Bool = true, exactOfferPrice: Double? = nil,
         noticeDays: Int = 0) {
        self.id = id
        self.title = title
        self.itemName = itemName
        self.business = business
        self.originalPrice = originalPrice
        self.discountPercent = discountPercent
        self.startsAt = startsAt
        self.endsAt = endsAt
        self.symbol = symbol
        self.pickupAvailable = pickupAvailable
        self.badge = badge ?? (discountPercent > 0 ? "\(discountPercent)% OFF" : "OFFER")
        self.terms = terms
        self.quantityLeft = quantityLeft
        self.featuredTag = featuredTag
        self.isApproved = isApproved
        self.exactOfferPrice = exactOfferPrice
        self.noticeDays = noticeDays
    }

    /// Price of one item with the offer: the seller's exact price when set, otherwise worked out from the percent.
    var offerPrice: Double { exactOfferPrice ?? originalPrice * Double(100 - discountPercent) / 100 }

    /// The badge as customers see it: "20% OFF" and "FREE" have Arabic, a seller's own words stay as written.
    var badgeText: String {
        guard AppText.isArabic else { return badge }
        return switch badge {
        case "\(discountPercent)% OFF": "خصم \(discountPercent)%"
        case "FREE": "مجانًا"
        case "OFFER": "عرض"
        default: AppText.translated(badge)
        }
    }

    func isExpired(at now: Date = .now) -> Bool { endsAt <= now }

    func hasStarted(at now: Date = .now) -> Bool { startsAt.map { $0 <= now } ?? true }

    /// Ending within the next 24 hours (and not already expired).
    func isEndingSoon(at now: Date = .now) -> Bool {
        !isExpired(at: now) && endsAt.timeIntervalSince(now) <= 24 * 60 * 60
    }

    /// The last moment the offer can be used. A seller's offer ends at midnight after its
    /// last day (F05), so the day customers see comes from this, not from `endsAt`.
    private var lastMoment: Date { endsAt.addingTimeInterval(-1) }

    /// Ends today, midnight included (the "Ending today" filter).
    func endsToday(at now: Date = .now) -> Bool {
        !isExpired(at: now) && Calendar.current.isDate(lastMoment, inSameDayAs: now)
    }

    /// "Ends in 5 hours", "Ends in 2 days", "Expired 15 Nov".
    func expiryText(at now: Date = .now) -> String {
        if AppText.isArabic { return arabicExpiryText(at: now) }
        if isExpired(at: now) {
            return "Expired " + lastMoment.formatted(.dateTime.day().month(.abbreviated).locale(AppText.locale))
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

    /// `expiryText` in Arabic, with the same rounding: "ينتهي خلال 5 ساعات".
    private func arabicExpiryText(at now: Date) -> String {
        if isExpired(at: now) {
            return "انتهى في " + lastMoment.formatted(.dateTime.day().month(.wide).locale(AppText.locale))
        }
        let seconds = endsAt.timeIntervalSince(now)
        let hours = Int(seconds / 3600)
        let left = if hours < 1 {
            AppText.arabicCount(max(1, Int(seconds / 60)), one: "دقيقة", two: "دقيقتين", few: "دقائق", many: "دقيقة")
        } else if hours < 24 {
            AppText.arabicCount(hours, one: "ساعة", two: "ساعتين", few: "ساعات", many: "ساعة")
        } else {
            AppText.arabicCount(Int((seconds / 86_400).rounded(.up)), one: "يوم", two: "يومين", few: "أيام", many: "يومًا")
        }
        return "ينتهي خلال " + left
    }

    /// Precise countdown for the offer box: "Ends in 3h 11m", "Ends in 2d 4h".
    func countdownText(at now: Date = .now) -> String {
        guard !isExpired(at: now) else { return AppText.string("Offer ended") }
        let total = Int(endsAt.timeIntervalSince(now))
        let days = total / 86_400, hours = (total % 86_400) / 3600, minutes = (total % 3600) / 60
        if days > 0 { return AppText.string("Ends in \(days)d \(hours)h") }
        if hours > 0 { return AppText.string("Ends in \(hours)h \(minutes)m") }
        return AppText.string("Ends in \(max(minutes, 1))m")
    }
}

// MARK: - Item made at home

/// A single product a business makes ("Homemade favourites", "Made at home").
struct MenuItem: Identifiable, Hashable {
    let id: UUID
    var name: String
    var price: Double
    var business: Business
    var details: String
    var symbol: String

    init(id: UUID = UUID(), name: String, price: Double, business: Business,
         details: String = "", symbol: String? = nil) {
        self.id = id
        self.name = name
        self.price = price
        self.business = business
        self.details = details
        self.symbol = symbol ?? business.category.symbol
    }
}
