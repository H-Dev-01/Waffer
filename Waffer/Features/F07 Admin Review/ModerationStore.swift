//
//  ModerationStore.swift
//  Waffer
//
//  F07 – Administrator Listing Review and Report Handling
//  Developer: Hasan Abbas (202305766) · Tester: Abbas Naser (202300580)
//
//  Customer reports (filed from Reels, F02) grouped per reported item, the
//  review queue of offers submitted by sellers (F05), and a log of the
//  admin's decisions for accountability.
//

import Foundation
import Observation

// MARK: - Reports

enum ReportReason: String, CaseIterable, Identifiable, Hashable {
    case misleading = "Misleading price or terms"
    case expired = "Offer has expired"
    case inappropriate = "Inappropriate content"
    case notHomeBusiness = "Not a real home business"
    case other = "Other"

    var id: Self { self }

    /// Shorter label used in the admin queue.
    var shortTitle: String {
        switch self {
        case .misleading: "Misleading price"
        case .expired: "Offer has expired"
        case .inappropriate: "Inappropriate content"
        case .notHomeBusiness: "Not a home business"
        case .other: "Other"
        }
    }
}

enum ReportTarget: Hashable {
    case reel(UUID)
    case offer(UUID)
}

struct Report: Identifiable, Hashable {
    let id = UUID()
    let reason: ReportReason
    let details: String
    let date: Date
}

enum ReportResolution: String, Hashable {
    case dismissed = "Dismissed"
    case warned = "Seller warned"
    case hidden = "Hidden"
}

/// All reports about one reel or offer, counted together (screen 7.4).
struct ReportCase: Identifiable, Hashable {
    let id: UUID
    let target: ReportTarget
    let title: String            // "Date bites 1+1 Fridays"
    let business: Business
    let symbol: String
    var reports: [Report]
    var resolution: ReportResolution?
    var resolvedAt: Date?

    var isOpen: Bool { resolution == nil }
    var kindLabel: String {
        if case .reel = target { return "Reel" }
        return "Offer"
    }

    /// Reasons with counts, most reported first (screen 7.5, element 3).
    /// Equal counts are sorted by name, so the order never changes.
    var groupedReasons: [(reason: ReportReason, count: Int, note: String?)] {
        var result: [(reason: ReportReason, count: Int, note: String?)] = []
        for (reason, items) in Dictionary(grouping: reports, by: { $0.reason }) {
            let note = items.map(\.details).first { !$0.isEmpty }
            result.append((reason: reason, count: items.count, note: note))
        }
        return result.sorted {
            if $0.count != $1.count { return $0.count > $1.count }
            return $0.reason.shortTitle.localizedStandardCompare($1.reason.shortTitle) == .orderedAscending
        }
    }

    var topReason: ReportReason? { groupedReasons.first?.reason }
}

// MARK: - Admin log

struct AdminAction: Identifiable, Hashable {
    enum Kind: String { case approved = "Live", rejected = "Rejected", hidden = "Hidden", warned = "Warned", dismissed = "Dismissed" }

    let id = UUID()
    let kind: Kind
    let title: String            // "Approved · 20% off machboos tray"
    let business: String
    let symbol: String
    let date: Date
}

// MARK: - Listings waiting for review

/// An offer submitted by any seller, waiting in the review queue (screen 7.2).
struct PendingListing: Identifiable, Hashable {
    var id: UUID { offer.id }
    let offer: MerchantOffer
    let business: Business
    /// True for the signed-in seller's offers (MerchantOfferStore); false for other sellers' sample listings.
    let isFromMerchantStore: Bool
}

@Observable
final class ModerationStore {
    private(set) var cases: [ReportCase]
    private(set) var actions: [AdminAction]
    /// Listings from other sellers (until there is a backend, the signed-in seller's
    /// offers come from MerchantOfferStore).
    private(set) var otherSellerListings: [PendingListing]

    init(sample: Bool = true) {
        cases = sample ? Self.sampleCases() : []
        actions = sample ? Self.sampleActions() : []
        otherSellerListings = sample ? Self.sampleListings() : []
    }

    // MARK: Reports (filed by customers in F02)

    func submitReport(reason: ReportReason, details: String, about reel: Reel) {
        let report = Report(reason: reason,
                            details: String(details.trimmingCharacters(in: .whitespacesAndNewlines).prefix(300)),
                            date: .now)
        if let index = cases.firstIndex(where: { $0.target == .reel(reel.id) && $0.isOpen }) {
            cases[index].reports.append(report)
        } else {
            cases.append(ReportCase(id: UUID(), target: .reel(reel.id), title: reel.caption.components(separatedBy: ".").first ?? reel.caption,
                                    business: reel.business, symbol: reel.symbol, reports: [report]))
        }
    }

    var openCases: [ReportCase] { cases.filter(\.isOpen).sorted { $0.reports.count > $1.reports.count } }
    var resolvedCases: [ReportCase] {
        cases.filter { !$0.isOpen }.sorted { ($0.resolvedAt ?? .distantPast) > ($1.resolvedAt ?? .distantPast) }
    }

    func reportCase(id: UUID) -> ReportCase? { cases.first { $0.id == id } }

    /// Dismiss, warn or hide (screen 7.5). Hiding is applied by the caller to the reel or offer.
    func resolve(caseID: UUID, with resolution: ReportResolution) {
        guard let index = cases.firstIndex(where: { $0.id == caseID }) else { return }
        cases[index].resolution = resolution
        cases[index].resolvedAt = .now
        let item = cases[index]
        let kind: AdminAction.Kind = switch resolution {
        case .dismissed: .dismissed
        case .warned: .warned
        case .hidden: .hidden
        }
        let verb = switch resolution {
        case .dismissed: "Dismissed report on"
        case .warned: "Warned seller about"
        case .hidden: "Hidden"
        }
        log(kind, title: "\(verb) \(item.kindLabel.lowercased()) after \(item.reports.count) report\(item.reports.count == 1 ? "" : "s")",
            business: item.business.name, symbol: item.symbol)
    }

    // MARK: Listing decisions (screen 7.3)

    /// Approves a listing: the offer goes Live on Home and, with its photo or video, in Reels.
    func approve(_ listing: PendingListing, merchantOffers: MerchantOfferStore,
                 discovery: DiscoveryStore, reels: ReelStore) {
        if listing.isFromMerchantStore {
            merchantOffers.approve(id: listing.id, publishTo: discovery)
        } else {
            discovery.publish(listing.offer.customerOffer(business: listing.business))
            removeOtherSellerListing(id: listing.id)
        }
        reels.publishReel(for: listing.offer, business: listing.business)
        log(.approved, title: "Approved · \(listing.offer.title)",
            business: listing.business.name, symbol: listing.offer.category.symbol)
    }

    /// Rejects a listing with the reason the seller sees in My Offers (5.1).
    /// A blank reason is refused here as well as on the screen: nothing changes and it returns false.
    @discardableResult
    func reject(_ listing: PendingListing, reason: String, merchantOffers: MerchantOfferStore) -> Bool {
        guard let reason = Self.rejectionText(reason) else { return false }
        if listing.isFromMerchantStore {
            merchantOffers.reject(id: listing.id, reason: reason)
        } else {
            removeOtherSellerListing(id: listing.id)
        }
        log(.rejected, title: "Rejected · \(listing.offer.title)",
            business: listing.business.name, symbol: listing.offer.category.symbol)
        return true
    }

    /// The reason as the seller sees it ("Price doesn't match."), or nil when it is blank.
    static func rejectionText(_ reason: String) -> String? {
        let trimmed = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return trimmed.hasSuffix(".") ? trimmed : trimmed + "."
    }

    func removeOtherSellerListing(id: UUID) {
        otherSellerListings.removeAll { $0.id == id }
    }

    func log(_ kind: AdminAction.Kind, title: String, business: String, symbol: String) {
        actions.insert(AdminAction(kind: kind, title: title, business: business, symbol: symbol, date: .now), at: 0)
    }

    // MARK: Sample data (Figma: Administrator · F07)

    private static func sampleCases() -> [ReportCase] {
        let now = Date.now
        return [
            ReportCase(id: .sample(201), target: .reel(ReelStore.dateBitesReelID), title: "Date bites 1+1 Fridays",
                       business: SampleData.lugaimat, symbol: "birthday.cake",
                       reports: [Report(reason: .misleading, details: "Price in the video is BD 2, menu says BD 3", date: now.addingTimeInterval(-7200)),
                                 Report(reason: .misleading, details: "", date: now.addingTimeInterval(-6000)),
                                 Report(reason: .misleading, details: "", date: now.addingTimeInterval(-3000)),
                                 Report(reason: .inappropriate, details: "", date: now.addingTimeInterval(-1000))]),
            ReportCase(id: .sample(202), target: .offer(SampleData.henna.id), title: "Free kids' henna",
                       business: SampleData.hennaHouse, symbol: "hand.raised",
                       reports: [Report(reason: .expired, details: "Still showing but she said it ended", date: now.addingTimeInterval(-20_000))]),
            ReportCase(id: .sample(203), target: .reel(ReelStore.bakhoorReelID), title: "Making bakhoor",
                       business: SampleData.noorBakhoor, symbol: "flame",
                       reports: [Report(reason: .inappropriate, details: "", date: now.addingTimeInterval(-30_000)),
                                 Report(reason: .inappropriate, details: "Loud music", date: now.addingTimeInterval(-25_000))]),
        ]
    }

    private static func sampleActions() -> [AdminAction] {
        let now = Date.now
        return [
            AdminAction(kind: .approved, title: "Approved · 20% off machboos tray", business: "Umm Ali's Kitchen",
                        symbol: "fork.knife", date: now.addingTimeInterval(-600)),
            AdminAction(kind: .rejected, title: "Rejected · Rangina tray, 2 for BD 5", business: "Umm Ali's Kitchen",
                        symbol: "takeoutbag.and.cup.and.straw", date: now.addingTimeInterval(-3600)),
            AdminAction(kind: .hidden, title: "Hidden reel after 4 reports", business: "Luqaimat Lulu",
                        symbol: "birthday.cake", date: now.addingTimeInterval(-86_400)),
        ]
    }

    private static func sampleListings() -> [PendingListing] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)

        var sadu = MerchantOffer(id: .sample(301))
        sadu.title = "Sadu tote bag, 30% off"
        sadu.category = .crafts
        sadu.originalPrice = 14.000
        sadu.offerPrice = 9.800
        sadu.endDate = calendar.date(byAdding: .day, value: 12, to: today) ?? today
        sadu.terms = "Made to order in 3 days"
        sadu.media = OfferMedia(kind: .photo)
        sadu.storedStatus = .pending
        sadu.submittedAt = Date.now.addingTimeInterval(-86_400)

        var henna = MerchantOffer(id: .sample(302))
        henna.title = "Eid henna, 2 hands for BD 8"
        henna.category = .henna
        henna.originalPrice = 10.000
        henna.offerPrice = 8.000
        henna.endDate = calendar.date(byAdding: .day, value: 20, to: today) ?? today
        henna.terms = "Home visits only · Book 2 days ahead"
        henna.pickupAvailable = false
        henna.media = OfferMedia(kind: .video, duration: 42)
        henna.storedStatus = .pending
        henna.submittedAt = Date.now.addingTimeInterval(-7200)

        return [
            PendingListing(offer: sadu, business: SampleData.saduByFatima, isFromMerchantStore: false),
            PendingListing(offer: henna, business: SampleData.hennaHouse, isFromMerchantStore: false),
        ]
    }
}
