//
//  DiscoveryStore.swift
//  Waffer
//
//  F01 – Deals Browsing, Search, Filters and Offer Details
//  Developer: Ali Khalifa (202303526) · Tester: Hasan Abbas (202305766)
//
//  The catalogue of home businesses, their live offers and items, plus the
//  customer's chosen area (shared with F06), favourite businesses and
//  recent searches. Only approved (F07), unexpired offers are shown.
//

import Foundation
import CoreLocation
import Observation

/// A business row in search results, with the offer that made it match.
struct BusinessResult: Identifiable, Hashable {
    var id: UUID { business.id }
    let business: Business
    let offer: Offer?
    let distance: CLLocationDistance
}

struct SearchResults {
    var businesses: [BusinessResult] = []
    var items: [MenuItem] = []

    var count: Int { businesses.count + items.count }
    var isEmpty: Bool { count == 0 }
}

@Observable
final class DiscoveryStore {
    private(set) var businesses: [Business]
    private(set) var offers: [Offer]
    private(set) var items: [MenuItem]

    /// The area used by Home and the map (screen 6.3). Persisted between launches.
    var selectedArea: Area {
        didSet { defaults.set(selectedArea.id, forKey: Keys.area) }
    }

    private(set) var favouriteBusinessIDs: Set<UUID>
    private(set) var recentSearches: [String]

    /// Categories the customer wants first (AUTH-2 onboarding interests), set by
    /// Privacy › Personalised offers in #77. Empty means no preference. Home doesn't
    /// use it yet.
    var preferredCategories: Set<BusinessCategory> = []

    private let defaults: UserDefaults

    private enum Keys {
        static let area = "discovery.selectedArea"
        static let favourites = "discovery.favouriteBusinesses"
        static let recents = "discovery.recentSearches"
    }

    init(businesses: [Business] = SampleData.businesses,
         offers: [Offer] = SampleData.offers,
         items: [MenuItem] = SampleData.items,
         defaults: UserDefaults = .standard) {
        self.businesses = businesses
        self.offers = offers
        self.items = items
        self.defaults = defaults

        let areaID = defaults.string(forKey: Keys.area)
        selectedArea = Area.all.first { $0.id == areaID } ?? .muharraq
        favouriteBusinessIDs = Set((defaults.stringArray(forKey: Keys.favourites) ?? [])
            .compactMap(UUID.init(uuidString:)))
        recentSearches = defaults.stringArray(forKey: Keys.recents) ?? ["Machboos", "Luqaimat", "Bakhoor"]
    }

    // MARK: Offers

    /// Approved offers that haven't ended.
    func liveOffers(now: Date = .now) -> [Offer] {
        offers.filter { $0.isApproved && !$0.isExpired(at: now) }
    }

    /// The offer shown on a business page: the one ending soonest.
    func currentOffer(for business: Business, now: Date = .now) -> Offer? {
        liveOffers(now: now)
            .filter { $0.business.id == business.id }
            .min { $0.endsAt < $1.endsAt }
    }

    /// The offer for one item (the "Use offer" button on the item sheet): the live offer
    /// for that item, or the business's current offer when the item has none (#89).
    func offer(for item: MenuItem, now: Date = .now) -> Offer? {
        let businessOffers = liveOffers(now: now).filter { $0.business.id == item.business.id }
        let itemOffer = businessOffers
            .filter { $0.itemName.compare(item.name, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame }
            .min { $0.endsAt < $1.endsAt }
        return itemOffer ?? businessOffers.min { $0.endsAt < $1.endsAt }
    }

    /// Offers for the Home banner carousel (screen 1.1, element 4).
    func featuredOffers(now: Date = .now) -> [Offer] {
        liveOffers(now: now).filter { $0.featuredTag != nil }
    }

    /// Items for the "Homemade favourites" strip, from businesses taking orders.
    var favouriteItems: [MenuItem] {
        items.filter { $0.business.isTakingOrders }
    }

    /// The deals feed (screen 1.2), nearest first, optionally limited to one category.
    func feed(category: BusinessCategory?, from reference: CLLocation, now: Date = .now) -> [Offer] {
        liveOffers(now: now)
            .filter { category == nil || $0.business.category == category }
            .sorted { distance(to: $0.business, from: reference) < distance(to: $1.business, from: reference) }
    }

    /// Hides an offer from customers after a report (F07). It stays in the seller's list.
    func hide(offerID: UUID) {
        guard let index = offers.firstIndex(where: { $0.id == offerID }) else { return }
        offers[index].isApproved = false
    }

    /// Adds or replaces an offer once an admin approves it (F05 -> F07 -> customers).
    func publish(_ offer: Offer) {
        if let index = offers.firstIndex(where: { $0.id == offer.id }) {
            offers[index] = offer
        } else {
            offers.append(offer)
        }
    }

    // MARK: Search (1.3 – 1.5)

    func search(_ query: String, filters: DealFilters, from reference: CLLocation, now: Date = .now) -> SearchResults {
        let terms = Self.searchKey(query)
            .split(separator: " ")
            .map(String.init)

        func matches(_ fields: [String]) -> Bool {
            guard !terms.isEmpty else { return true }
            let haystack = Self.searchKey(fields.joined(separator: " "))
            return terms.allSatisfy { haystack.contains($0) }
        }

        let live = liveOffers(now: now)

        func passesFilters(_ business: Business, offer: Offer?) -> Bool {
            if !filters.categories.isEmpty, !filters.categories.contains(business.category) { return false }
            if filters.pickupOnly {
                guard business.fulfilment.contains(.pickup), offer?.pickupAvailable ?? true else { return false }
            }
            if filters.endingToday {
                guard let offer, offer.endsToday(at: now) else { return false }
            }
            return true
        }

        // Home businesses: match on the business itself or on any of its live offers.
        var businessResults: [BusinessResult] = []
        for business in businesses {
            let businessOffers = live.filter { $0.business.id == business.id }
            let businessMatches = matches([business.name, business.owner, business.category.rawValue, business.area.name])
            let matchingOffer = businessOffers
                .filter { businessMatches || matches([$0.title, $0.itemName]) }
                .filter { passesFilters(business, offer: $0) }
                .min { $0.endsAt < $1.endsAt }

            if let matchingOffer {
                businessResults.append(BusinessResult(business: business, offer: matchingOffer,
                                                      distance: distance(to: business, from: reference)))
            } else if businessMatches, passesFilters(business, offer: nil) {
                businessResults.append(BusinessResult(business: business, offer: nil,
                                                      distance: distance(to: business, from: reference)))
            }
        }

        switch filters.sort {
        case .nearest:
            businessResults.sort { $0.distance < $1.distance }
        case .endingSoon:
            businessResults.sort { ($0.offer?.endsAt ?? .distantFuture) < ($1.offer?.endsAt ?? .distantFuture) }
        case .biggestDiscount:
            businessResults.sort { ($0.offer?.discountPercent ?? -1) > ($1.offer?.discountPercent ?? -1) }
        }

        // Items made at home.
        let itemResults = items
            .filter { matches([$0.name, $0.details, $0.business.name]) }
            .filter { item in
                let offer = live.filter { $0.business.id == item.business.id }.min { $0.endsAt < $1.endsAt }
                return passesFilters(item.business, offer: filters.endingToday ? offer : nil)
            }
            .sorted { distance(to: $0.business, from: reference) < distance(to: $1.business, from: reference) }

        return SearchResults(businesses: businessResults, items: itemResults)
    }

    /// Text as search compares it: case and accents folded, and curly apostrophes made straight,
    /// because the iOS keyboard types ’ in "umm ali’s" while names use ' (#88).
    static func searchKey(_ text: String) -> String {
        var key = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
        for apostrophe in ["\u{2019}", "\u{2018}", "\u{02BC}", "\u{2032}", "`"] {
            key = key.replacingOccurrences(of: apostrophe, with: "'")
        }
        return key
    }

    func recordSearch(_ query: String) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        recentSearches.removeAll { $0.caseInsensitiveCompare(trimmed) == .orderedSame }
        recentSearches.insert(trimmed.prefix(1).uppercased() + trimmed.dropFirst(), at: 0)
        recentSearches = Array(recentSearches.prefix(6))
        defaults.set(recentSearches, forKey: Keys.recents)
    }

    func clearRecentSearches() {
        recentSearches = []
        defaults.set(recentSearches, forKey: Keys.recents)
    }

    // MARK: Favourites (heart on the business page)

    func isFavourite(_ business: Business) -> Bool { favouriteBusinessIDs.contains(business.id) }

    func toggleFavourite(_ business: Business) {
        if favouriteBusinessIDs.contains(business.id) {
            favouriteBusinessIDs.remove(business.id)
        } else {
            favouriteBusinessIDs.insert(business.id)
        }
        defaults.set(favouriteBusinessIDs.map(\.uuidString), forKey: Keys.favourites)
    }

    // MARK: Areas and distance

    func businessCount(in area: Area) -> Int {
        businesses.filter { $0.area.id == area.id }.count
    }

    func businesses(in category: BusinessCategory?) -> [Business] {
        businesses.filter { category == nil || $0.category == category }
    }

    /// The point distances are measured from: the user's location if known, otherwise the chosen area.
    /// A user location outside Bahrain (e.g. the simulator's default) is ignored.
    func referenceLocation(user: CLLocation?) -> CLLocation {
        let areaCenter = CLLocation(latitude: selectedArea.latitude, longitude: selectedArea.longitude)
        guard let user, Self.isInBahrain(user) else { return areaCenter }
        return user
    }

    static func isInBahrain(_ location: CLLocation) -> Bool {
        (25.5...26.4).contains(location.coordinate.latitude)
            && (50.3...50.9).contains(location.coordinate.longitude)
    }

    func distance(to business: Business, from reference: CLLocation) -> CLLocationDistance {
        reference.distance(from: business.location)
    }

    static func distanceText(_ meters: CLLocationDistance) -> String {
        if meters < 1000 { return "\(Int((meters / 10).rounded()) * 10) m" }
        return (meters / 1000).formatted(.number.precision(.fractionLength(1))) + " km"
    }
}
