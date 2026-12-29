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
//  BE-3: when the app is live, reports and pending offers come from Firestore
//  while the admin console is open, and decisions are saved there, so every
//  customer sees them. In demo mode the sample data is used.
//

import Foundation
import Observation
import OSLog
import FirebaseFirestore

// MARK: - Reports

enum ReportReason: String, CaseIterable, Identifiable, Hashable {
    case misleading = "Misleading price or terms"
    case expired = "Offer has expired"
    case inappropriate = "Inappropriate content"
    case notHomeBusiness = "Not a real home business"
    case rude = "Rude or bullying"
    case spam = "Spam or advertising"
    case other = "Other"

    var id: Self { self }

    static let forReels: [ReportReason] = [.misleading, .expired, .inappropriate, .notHomeBusiness, .other]
    static let forComments: [ReportReason] = [.rude, .spam, .inappropriate, .other]

    /// Shorter label used in the admin queue.
    var shortTitle: String {
        switch self {
        case .misleading: "Misleading price"
        case .expired: "Offer has expired"
        case .inappropriate: "Inappropriate content"
        case .notHomeBusiness: "Not a home business"
        case .rude: "Rude or bullying"
        case .spam: "Spam"
        case .other: "Other"
        }
    }
}

/// Plain data, used as a key when reports are grouped, so it is nonisolated.
nonisolated enum ReportTarget: Hashable {
    case reel(UUID)
    case offer(UUID)
    /// One customer's comment on a reel.
    case comment(UUID, reelID: UUID)
}

struct Report: Identifiable, Hashable {
    var id = UUID()
    let reason: ReportReason
    let details: String
    let date: Date
}

enum ReportResolution: String, Hashable {
    case dismissed = "Dismissed"
    case warned = "Seller warned"
    case hidden = "Hidden"

    /// What the admin reads. The raw values are saved in Firestore (reports/{id}.resolution),
    /// so they stay as they are: nothing is sent to the seller, the warning is only recorded.
    var title: String { self == .warned ? "Warning recorded" : rawValue }
}

/// All reports about one reel, offer or comment, counted together (screen 7.4).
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
        switch target {
        case .reel: return "Reel"
        case .offer: return "Offer"
        case .comment: return "Comment"
        }
    }
    /// A warning goes to the business, so it isn't offered for a customer's comment.
    var canWarnBusiness: Bool {
        if case .comment = target { return false }
        return true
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
    /// The offer's photo on Cloudinary (BE-3), when it has one.
    var photoURL: URL?
    /// Set when this is a change to an offer that is already live (BE-6).
    var replacesOfferID: UUID?
}

@Observable
final class ModerationStore {
    private(set) var cases: [ReportCase]
    private(set) var actions: [AdminAction]
    /// Listings from other sellers: pending offers in Firestore, or samples in demo mode.
    /// In demo mode the signed-in seller's offers come from MerchantOfferStore; live, all
    /// sellers' offers are here (BE-6).
    private(set) var otherSellerListings: [PendingListing]
    /// Why a decision wasn't applied; the admin console shows it.
    var decisionProblem: String?

    init(sample: Bool = true) {
        cases = sample ? Self.sampleCases() : []
        actions = sample ? Self.sampleActions() : []
        otherSellerListings = sample ? Self.sampleListings() : []
    }

    // MARK: Reports (filed by customers in F02)

    /// Reports a reel, or one comment on it when `comment` is given.
    func submitReport(reason: ReportReason, details: String, about reel: Reel, comment: ReelComment? = nil) {
        let report = Report(reason: reason,
                            details: String(details.trimmingCharacters(in: .whitespacesAndNewlines).prefix(300)),
                            date: .now)
        if Backend.isLive {
            Task { await saveReport(report, about: reel, comment: comment) }
            return
        }
        let target: ReportTarget = comment.map { ReportTarget.comment($0.id, reelID: reel.id) } ?? .reel(reel.id)
        if let index = cases.firstIndex(where: { $0.target == target && $0.isOpen }) {
            cases[index].reports.append(report)
        } else {
            cases.append(ReportCase(id: UUID(), target: target, title: Self.reportTitle(reel, comment),
                                    business: reel.business, symbol: Self.reportSymbol(reel, comment), reports: [report]))
        }
    }

    /// What the admin sees: the start of the comment, or the first sentence of the reel's caption.
    private static func reportTitle(_ reel: Reel, _ comment: ReelComment?) -> String {
        if let comment { return "“\(comment.text.prefix(140))” – \(comment.author)" }
        return reel.caption.components(separatedBy: ".").first ?? reel.caption
    }

    private static func reportSymbol(_ reel: Reel, _ comment: ReelComment?) -> String {
        comment == nil ? reel.symbol : "bubble.left"
    }

    var openCases: [ReportCase] { cases.filter(\.isOpen).sorted { $0.reports.count > $1.reports.count } }
    var resolvedCases: [ReportCase] {
        cases.filter { !$0.isOpen }.sorted { ($0.resolvedAt ?? .distantPast) > ($1.resolvedAt ?? .distantPast) }
    }

    func reportCase(id: UUID) -> ReportCase? { cases.first { $0.id == id } }

    /// Dismiss, warn or hide (screen 7.5). Hiding is applied by the caller to the reel, offer or comment.
    func resolve(caseID: UUID, with resolution: ReportResolution) {
        guard let index = cases.firstIndex(where: { $0.id == caseID }) else { return }
        cases[index].resolution = resolution
        cases[index].resolvedAt = .now
        let item = cases[index]
        if isLive { saveResolution(of: item) }
        let kind: AdminAction.Kind = switch resolution {
        case .dismissed: .dismissed
        case .warned: .warned
        case .hidden: .hidden
        }
        let verb = switch resolution {
        case .dismissed: "Dismissed report on"
        case .warned: "Warning recorded for"
        case .hidden: "Hidden"
        }
        log(kind, title: "\(verb) \(item.kindLabel.lowercased()) after \(item.reports.count) report\(item.reports.count == 1 ? "" : "s")",
            business: item.business.name, symbol: item.symbol)
    }

    // MARK: Offer reports (filed by customers on the business page, F01)

    func submitReport(reason: ReportReason, details: String, about offer: Offer) {
        let report = Report(reason: reason,
                            details: String(details.trimmingCharacters(in: .whitespacesAndNewlines).prefix(300)),
                            date: .now)
        if Backend.isLive {
            Task { await saveReport(report, about: offer) }
            return
        }
        if let index = cases.firstIndex(where: { $0.target == .offer(offer.id) && $0.isOpen }) {
            cases[index].reports.append(report)
        } else {
            cases.append(ReportCase(id: UUID(), target: .offer(offer.id), title: offer.title,
                                    business: offer.business, symbol: offer.symbol, reports: [report]))
        }
    }

    private func saveReport(_ report: Report, about offer: Offer) async {
        do {
            let uid = try await Backend.ensureSignedIn()
            let record = ReportRecord(targetType: .offer, targetID: offer.id.uuidString, title: offer.title,
                                      businessID: offer.business.id.uuidString, symbol: offer.symbol,
                                      reason: report.reason.rawValue, details: report.details,
                                      reporterUID: uid, createdAt: report.date)
            Backend.save("report") { batch in
                try batch.setData(from: record, forDocument: Backend.collection(FirestorePath.reports)
                    .document(report.id.uuidString))
            }
        } catch {
            Backend.log.error("Report not sent: \(error.localizedDescription, privacy: .public)")
        }
    }

    // MARK: Listing decisions (screen 7.3)

    /// Approves a listing: the offer goes Live on Home and, with its photo or video, in Reels.
    func approve(_ listing: PendingListing, merchantOffers: MerchantOfferStore,
                 discovery: DiscoveryStore, reels: ReelStore) {
        if isLive, let original = listing.replacesOfferID {
            approveChange(listing, to: original, discovery: discovery, reels: reels)
            return
        }
        let offer = listing.offer
        let previous = discovery.offers.first { $0.id == offer.id }
        if listing.isFromMerchantStore {
            merchantOffers.approve(id: listing.id, publishTo: discovery)
        } else {
            discovery.publish(offer.customerOffer(business: listing.business, replacing: previous))
            removeOtherSellerListing(id: listing.id)
        }
        if isLive { saveApproval(of: listing) }
        if !isLive || !reels.updateReel(for: offer, business: listing.business, previous: previous) {
            reels.publishReel(for: offer, business: listing.business, photoURL: listing.photoURL)
        }
        log(.approved, title: "Approved · \(listing.offer.title)",
            business: listing.business.name, symbol: listing.offer.category.symbol)
    }

    /// Approves a change to a live offer (BE-6). The server checks first that the offer is still live:
    /// one that staff hid after a report stays hidden (Hasan's test on #146). Customers see the
    /// change, as the offer it belongs to, only after that check.
    private func approveChange(_ listing: PendingListing, to original: UUID,
                               discovery: DiscoveryStore, reels: ReelStore) {
        guard let change = offerDocuments?.first(where: { $0.id == listing.id }) else { return }
        removeOtherSellerListing(id: listing.id)
        Task {
            do {
                guard try await Self.saveChange(change, to: original) else {
                    decisionProblem = "“\(listing.offer.title)” was hidden from customers, so it stays hidden. "
                        + "The change went back to \(listing.business.name)."
                    return
                }
                let offer = listing.offer.withID(original)
                let previous = discovery.offers.first { $0.id == original }
                discovery.publish(offer.customerOffer(business: listing.business, replacing: previous))
                if !reels.updateReel(for: offer, business: listing.business, previous: previous) {
                    reels.publishReel(for: offer, business: listing.business, photoURL: listing.photoURL)
                }
                log(.approved, title: "Approved · \(listing.offer.title)",
                    business: listing.business.name, symbol: listing.offer.category.symbol)
            } catch {
                Backend.log.error("Change not approved: \(error.localizedDescription, privacy: .public)")
                rebuildListings()   // back in the queue
                decisionProblem = "“\(listing.offer.title)” wasn't approved. Check your connection and try again."
            }
        }
    }

    /// Copies the change onto its offer and deletes the document that waited. Returns false when the
    /// offer isn't live any more: the seller gets the change back and customers don't see it.
    private static func saveChange(_ change: SellerOfferDocument, to original: UUID) async throws -> Bool {
        let offerReference = offerDocument(original)
        let changeReference = offerDocument(change.id)
        let approved = change.approvedChange
        let returned = change.returnedChange(reason: nil)
        let value = try await Backend.db.runTransaction { transaction, errorPointer in
            do {
                let status = try transaction.getDocument(offerReference).get("status") as? String
                if status == OfferRecord.Status.approved.rawValue {
                    transaction.updateData(approved, forDocument: offerReference)
                } else if status == OfferRecord.Status.rejected.rawValue {
                    transaction.updateData(returned, forDocument: offerReference)
                }   // pending: the seller has already sent a newer version of the whole offer
                transaction.deleteDocument(changeReference)
                return status == OfferRecord.Status.approved.rawValue
            } catch {
                errorPointer?.pointee = error as NSError
                return nil
            }
        }
        return value as? Bool ?? false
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
        if isLive { saveRejection(of: listing, reason: reason) }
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

    // MARK: Live data (BE-3)

    /// True once the console is signed in and reads Firestore instead of the samples.
    @ObservationIgnored private var isLive = false
    @ObservationIgnored private var businesses: [UUID: Business] = [:]
    /// nil until the first answer arrives.
    @ObservationIgnored private var reportRecords: [(id: UUID, record: ReportRecord)]?
    @ObservationIgnored private var offerDocuments: [SellerOfferDocument]?

    private static func offerDocument(_ id: UUID) -> DocumentReference {
        Backend.collection(FirestorePath.offers).document(id.uuidString)
    }

    /// Follows reports and pending offers while the admin console is open. Customers' phones
    /// never read the reports.
    func follow() async {
        guard Backend.isLive else { return }
        do { try await Backend.ensureSignedIn() } catch {
            Backend.log.error("Moderation stays on sample data: \(error.localizedDescription, privacy: .public)")
            return
        }
        if !isLive {
            isLive = true
            cases = []
            actions = []
            otherSellerListings = []
        }
        async let businesses: Void = followBusinesses()
        async let reports: Void = followReports()
        async let offers: Void = followPendingOffers()
        _ = await (businesses, reports, offers)
    }

    private func followBusinesses() async {
        for await records in Backend.listen(to: Backend.collection(FirestorePath.businesses), { snapshot in
            snapshot.documents.compactMap { document in
                (try? document.data(as: BusinessRecord.self)).map { (id: document.documentID, record: $0) }
            }
        }) {
            let loaded = records.compactMap { $0.record.business(id: $0.id) }
            businesses = Dictionary(loaded.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            rebuildCases()
            rebuildListings()
        }
    }

    private func followReports() async {
        for await records in Backend.listen(to: Backend.collection(FirestorePath.reports), { snapshot in
            snapshot.documents.compactMap { document -> (id: UUID, record: ReportRecord)? in
                guard let id = UUID(uuidString: document.documentID),
                      let record = try? document.data(as: ReportRecord.self) else { return nil }
                return (id: id, record: record)
            }
        }) {
            reportRecords = records
            rebuildCases()
        }
    }

    private func followPendingOffers() async {
        let query = Backend.collection(FirestorePath.offers)
            .whereField("status", isEqualTo: OfferRecord.Status.pending.rawValue)
        for await records in Backend.listen(to: query, { snapshot in
            snapshot.documents.compactMap { SellerOfferDocument($0) }
        }) {
            offerDocuments = records
            rebuildListings()
        }
    }

    private func rebuildCases() {
        guard let reportRecords, !businesses.isEmpty else { return }
        cases = ReportRecord.cases(from: reportRecords, businesses: businesses)
    }

    /// Offers that ended while waiting are left out, like the seller's own expired offers.
    private func rebuildListings() {
        guard let offerDocuments, !businesses.isEmpty else { return }
        otherSellerListings = offerDocuments.compactMap { document in
            guard document.offer.endsAt > .now,
                  let businessID = UUID(uuidString: document.offer.businessID),
                  let business = businesses[businessID] else { return nil }
            // The seller's own dates, category and video too (BE-6).
            let listing = document.merchantOffer(business: business)
            return PendingListing(offer: listing, business: business, isFromMerchantStore: false,
                                  photoURL: listing.media?.photoURL, replacesOfferID: document.replacesOfferID)
        }
    }

    private func saveReport(_ report: Report, about reel: Reel, comment: ReelComment?) async {
        do {
            let uid = try await Backend.ensureSignedIn()
            var record = ReportRecord(targetType: comment == nil ? .reel : .comment,
                                      targetID: (comment?.id ?? reel.id).uuidString,
                                      title: Self.reportTitle(reel, comment),
                                      businessID: reel.business.id.uuidString,
                                      symbol: Self.reportSymbol(reel, comment),
                                      reason: report.reason.rawValue, details: report.details,
                                      reporterUID: uid, createdAt: report.date)
            if comment != nil { record.reelID = reel.id.uuidString }
            Backend.save("report") { batch in
                try batch.setData(from: record, forDocument: Backend.collection(FirestorePath.reports)
                    .document(report.id.uuidString))
            }
        } catch {
            Backend.log.error("Report not sent: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Closes every report in the case. A hidden offer also leaves the customers' app; a hidden
    /// reel or comment is saved by `ReelStore`.
    private func saveResolution(of item: ReportCase) {
        guard let resolution = item.resolution, let resolvedAt = item.resolvedAt else { return }
        Backend.save("report decision") { batch in
            for report in item.reports {
                batch.updateData(["resolution": resolution.rawValue, "resolvedAt": Timestamp(date: resolvedAt)],
                                 forDocument: Backend.collection(FirestorePath.reports).document(report.id.uuidString))
            }
        }
        guard resolution == .hidden, case .offer(let offerID) = item.target else { return }
        // A change that waits for this offer leaves the queue and goes back to the seller, so approving
        // it can't show the hidden offer again (Hasan's test on #146).
        let change = offerDocuments?.first { $0.replacesOfferID == offerID }
        let reason = "Hidden after customer reports."
        Backend.save("hidden offer") { batch in
            batch.updateData(change?.returnedChange(reason: reason)
                                ?? ["status": OfferRecord.Status.rejected.rawValue, "rejectionReason": reason],
                             forDocument: Self.offerDocument(offerID))
            if let change { batch.deleteDocument(Self.offerDocument(change.id)) }
        }
    }

    /// Approved: every customer sees the offer. A change to a live offer goes through `approveChange`.
    private func saveApproval(of listing: PendingListing) {
        Backend.save("approved offer") { batch in
            batch.updateData(["status": OfferRecord.Status.approved.rawValue,
                              "rejectionReason": FieldValue.delete()], forDocument: Self.offerDocument(listing.id))
        }
    }

    /// Rejected: the seller reads `rejectionReason` from the offer (BE-6). An offer that was
    /// never in Firestore has nothing to update.
    private func saveRejection(of listing: PendingListing, reason: String) {
        guard offerDocuments?.contains(where: { $0.id == listing.id }) == true else { return }
        Backend.save("rejected offer") { batch in
            batch.updateData(["status": OfferRecord.Status.rejected.rawValue, "rejectionReason": reason],
                             forDocument: Self.offerDocument(listing.id))
        }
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
