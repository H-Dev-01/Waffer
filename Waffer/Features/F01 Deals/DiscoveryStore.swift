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
//  BE-2: when the app is live, businesses, their menus and approved offers
//  come from Firestore with live updates, and photos from Cloudinary. In demo
//  mode (or before Firestore is seeded) the sample data is kept.
//

import Foundation
import CoreLocation
import Observation
import OSLog
import FirebaseFirestore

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

    /// True after the customer chooses an area (6.3): Home, Search and the map then use that
    /// area even when location is on, until they tap "Show my location" on the map.
    /// Persisted with the area, so the deals still match the area shown on Home next time.
    var usesChosenArea: Bool {
        didSet { defaults.set(usesChosenArea, forKey: Keys.usesChosenArea) }
    }

    private(set) var favouriteBusinessIDs: Set<UUID>
    private(set) var recentSearches: [String]

    /// Categories the customer wants first (AUTH-2 onboarding interests), set by
    /// Privacy › Personalised offers in #77. Empty means no preference. Home's deals
    /// feed shows these categories first (`homeFeed`).
    var preferredCategories: Set<BusinessCategory> = []

    /// Cloudinary photos from Firestore (BE-2), by business, offer or menu item id.
    /// Empty in demo mode, where the artwork is shown instead.
    private(set) var photoURLs: [UUID: URL] = [:]

    /// Opening hours saved in Firestore, by business id. Empty in demo mode.
    private(set) var openingHours: [UUID: [OpeningHours]] = [:]

    private let defaults: UserDefaults

    private enum Keys {
        static let area = "discovery.selectedArea"
        static let usesChosenArea = "discovery.usesChosenArea"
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
        usesChosenArea = defaults.bool(forKey: Keys.usesChosenArea)
        favouriteBusinessIDs = Set((defaults.stringArray(forKey: Keys.favourites) ?? [])
            .compactMap(UUID.init(uuidString:)))
        recentSearches = defaults.stringArray(forKey: Keys.recents) ?? ["Machboos", "Luqaimat", "Bakhoor"]

        // Starts after the app's init has run Backend.configure(), so `Backend.isLive` is known.
        // Does nothing in demo mode, previews and tests.
        Task { [weak self] in await self?.follow() }
    }

    // MARK: Offers

    /// Approved offers that have started and haven't ended.
    func liveOffers(now: Date = .now) -> [Offer] {
        offers.filter { $0.isApproved && $0.hasStarted(at: now) && !$0.isExpired(at: now) }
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
                // The item's own offer, not whichever offer of the business ends first.
                passesFilters(item.business, offer: filters.endingToday ? self.offer(for: item, now: now) : nil)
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

    /// Whether distances come from the user's own location, not from an area.
    /// A user location outside Bahrain (e.g. the simulator's default) is ignored.
    func usesLocation(of user: CLLocation?) -> Bool {
        guard !usesChosenArea, let user else { return false }
        return Self.isInBahrain(user)
    }

    /// The point distances are measured from: the area if the customer chose one, otherwise
    /// the user's location if known, otherwise the area shown on Home.
    func referenceLocation(user: CLLocation?) -> CLLocation {
        if let user, usesLocation(of: user) { return user }
        return CLLocation(latitude: selectedArea.latitude, longitude: selectedArea.longitude)
    }

    /// The area named at the top of Home. While distances come from the customer's own location
    /// it is the area nearest to them, so it can't still name an area they chose before.
    func shownArea(user: CLLocation?) -> Area {
        guard let user, usesLocation(of: user) else { return selectedArea }
        func distance(_ area: Area) -> CLLocationDistance {
            user.distance(from: CLLocation(latitude: area.latitude, longitude: area.longitude))
        }
        return Area.all.min { distance($0) < distance($1) } ?? selectedArea
    }

    static func isInBahrain(_ location: CLLocation) -> Bool {
        (25.5...26.4).contains(location.coordinate.latitude)
            && (50.3...50.9).contains(location.coordinate.longitude)
    }

    func distance(to business: Business, from reference: CLLocation) -> CLLocationDistance {
        reference.distance(from: business.location)
    }

    static func distanceText(_ meters: CLLocationDistance) -> String {
        let isArabic = AppText.isArabic
        if meters < 1000 { return "\(Int((meters / 10).rounded()) * 10) \(isArabic ? "م" : "m")" }
        return (meters / 1000).formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "en"))) + (isArabic ? " كم" : " km")
    }

    // MARK: Personalised Home feed (BE-2)

    /// The Home deals feed: the same deals as `feed`, with the customer's preferred
    /// categories first when no category pill is picked. Each group stays nearest first.
    func homeFeed(category: BusinessCategory?, from reference: CLLocation, now: Date = .now) -> [Offer] {
        let deals = feed(category: category, from: reference, now: now)
        guard category == nil, !preferredCategories.isEmpty else { return deals }
        let preferred = deals.filter { preferredCategories.contains($0.business.category) }
        let others = deals.filter { !preferredCategories.contains($0.business.category) }
        return preferred + others
    }

    // MARK: Live data (BE-2)

    /// Approved offers from Firestore; nil until the first answer arrives.
    @ObservationIgnored private var offerRecords: [(id: String, record: OfferRecord)]?
    @ObservationIgnored private var menuRecords: [UUID: [(id: String, record: MenuItemRecord)]] = [:]
    @ObservationIgnored private var menuListeners: [UUID: Task<Void, Never>] = [:]
    /// True once Firestore has at least one business. Until then the sample data stays,
    /// so an empty (not yet seeded) project doesn't show an empty Home.
    @ObservationIgnored private var hasLiveCatalogue = false

    /// The Cloudinary photo for a business, offer or menu item, if it has one.
    func photoURL(for id: UUID) -> URL? { photoURLs[id] }

    /// Follows businesses, their menus and approved offers until the app quits.
    private func follow() async {
        guard Backend.isLive else { return }
        do { try await Backend.ensureSignedIn() } catch {
            Backend.log.error("Discovery stays on sample data: \(error.localizedDescription, privacy: .public)")
            return
        }
        async let businesses: Void = followBusinesses()
        async let offers: Void = followOffers()
        _ = await (businesses, offers)
    }

    private func followBusinesses() async {
        for await records in Backend.listen(to: Backend.collection(FirestorePath.businesses), { snapshot in
            snapshot.documents.compactMap { document in
                (try? document.data(as: BusinessRecord.self)).map { (id: document.documentID, record: $0) }
            }
        }) {
            let loaded = records.compactMap { entry in
                entry.record.business(id: entry.id).map {
                    (business: $0, photo: entry.record.photoURL, hours: entry.record.openingHours)
                }
            }
            guard !loaded.isEmpty else {
                Backend.log.notice("No businesses in Firestore yet: Discovery keeps the sample data.")
                continue
            }
            hasLiveCatalogue = true
            businesses = loaded.map(\.business)
            for entry in loaded {
                photoURLs[entry.business.id] = entry.photo.flatMap { URL(string: $0) }
                openingHours[entry.business.id] = entry.hours?.map {
                    OpeningHours(id: $0.id, title: $0.title, weekdays: Set($0.weekdays),
                                 isOpen: $0.isOpen, opensAt: $0.opensAt, closesAt: $0.closesAt)
                }
            }
            followMenus()
            rebuildOffers()
            rebuildItems()
        }
    }

    /// Only approved offers are read; expired ones are left out by `liveOffers`.
    private func followOffers() async {
        let query = Backend.collection(FirestorePath.offers)
            .whereField("status", isEqualTo: OfferRecord.Status.approved.rawValue)
        for await records in Backend.listen(to: query, { snapshot in
            snapshot.documents.compactMap { document in
                (try? document.data(as: OfferRecord.self)).map { (id: document.documentID, record: $0) }
            }
        }) {
            offerRecords = records
            rebuildOffers()
        }
    }

    /// One live menu listener per business: added for new businesses, removed for deleted ones.
    private func followMenus() {
        let ids = Set(businesses.map(\.id))
        for (id, listener) in menuListeners where !ids.contains(id) {
            listener.cancel()
            menuListeners[id] = nil
            menuRecords[id] = nil
        }
        for id in ids where menuListeners[id] == nil {
            menuListeners[id] = Task { [weak self] in await self?.followMenu(of: id) }
        }
    }

    private func followMenu(of businessID: UUID) async {
        let menu = Backend.collection(FirestorePath.businesses)
            .document(businessID.uuidString)
            .collection(FirestorePath.menu)
        for await records in Backend.listen(to: menu, { snapshot in
            snapshot.documents.compactMap { document in
                (try? document.data(as: MenuItemRecord.self)).map { (id: document.documentID, record: $0) }
            }
        }) {
            menuRecords[businessID] = records
            rebuildItems()
        }
    }

    /// Joins the offer records to the current businesses. An offer without its own photo
    /// shows its business's photo.
    private func rebuildOffers() {
        guard hasLiveCatalogue, let offerRecords else { return }
        let byID = Dictionary(businesses.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        offers = offerRecords.compactMap { entry in
            guard let businessID = UUID(uuidString: entry.record.businessID),
                  let business = byID[businessID],
                  let offer = entry.record.offer(id: entry.id, business: business) else { return nil }
            photoURLs[offer.id] = entry.record.photoURL.flatMap { URL(string: $0) } ?? photoURLs[business.id]
            return offer
        }
    }

    private func rebuildItems() {
        guard hasLiveCatalogue else { return }
        items = businesses.flatMap { business in
            (menuRecords[business.id] ?? []).compactMap { entry in
                guard let item = entry.record.menuItem(id: entry.id, business: business) else { return nil }
                photoURLs[item.id] = entry.record.photoURL.flatMap { URL(string: $0) }
                return item
            }
        }
    }
}
