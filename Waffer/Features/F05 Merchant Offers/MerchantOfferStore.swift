//
//  MerchantOfferStore.swift
//  Waffer
//
//  F05 – Merchant Offer and Promotional-Media Management
//  Developer: Mohamed Aswad (202303626)
//
//  The signed-in seller's offers. Submitting sends an offer to the admin
//  review queue (F07 – Hasan Abbas); approval publishes it to customers
//  through `DiscoveryStore.publish(_:)`.
//

import Foundation
import Observation

@Observable
final class MerchantOfferStore {
    /// The seller's home business (the business account, F12).
    let business: Business
    private(set) var offers: [MerchantOffer]
    /// Saved changes to live and pending offers that were not sent for review yet. They are
    /// kept apart, so My offers and the admin keep showing the version that is live or in review.
    private var unsentEdits: [UUID: MerchantOffer] = [:]

    init(business: Business = SampleData.ummAli, sample: Bool = true) {
        self.business = business
        offers = sample ? Self.sampleOffers() : []
    }

    // MARK: Queries

    func offer(id: UUID) -> MerchantOffer? { offers.first { $0.id == id } }

    /// The version the seller is editing: the unsent changes if there are any, else the offer.
    func editableOffer(id: UUID) -> MerchantOffer? {
        guard let current = offer(id: id) else { return nil }
        guard var edit = unsentEdits[id] else { return current }
        // The admin may have decided on the sent version since the changes were saved.
        edit.storedStatus = current.storedStatus
        edit.rejectionReason = current.rejectionReason
        edit.submittedAt = current.submittedAt
        return edit
    }

    func hasUnsentEdits(id: UUID) -> Bool { unsentEdits[id] != nil }

    func discardEdits(id: UUID) { unsentEdits[id] = nil }

    func offers(with status: MerchantOfferStatus?, now: Date = .now) -> [MerchantOffer] {
        offers
            .filter { status == nil || $0.status(at: now) == status }
            .sorted { lhs, rhs in
                let order: [MerchantOfferStatus] = [.live, .pending, .draft, .rejected, .expired]
                let left = order.firstIndex(of: lhs.status(at: now)) ?? 0
                let right = order.firstIndex(of: rhs.status(at: now)) ?? 0
                return left == right ? lhs.endDate < rhs.endDate : left < right
            }
    }

    func count(of status: MerchantOfferStatus, now: Date = .now) -> Int {
        offers.filter { $0.status(at: now) == status }.count
    }

    /// Live offers a reward campaign can be linked to (F10). A scheduled offer isn't one yet:
    /// customers could win a prize for an offer they can't see (Ali's note on #141).
    func liveOffers(now: Date = .now) -> [MerchantOffer] {
        offers.filter { $0.status(at: now) == .live && !$0.isScheduled(at: now) }.sorted { $0.endDate < $1.endDate }
    }

    // MARK: Actions

    /// Saves the form as a draft (screen 5.2, "Save draft").
    /// Changes to a live or pending offer are kept apart until they are submitted, so the
    /// seller never sees a new price marked Live that customers don't have (Ali's note on #107).
    /// Refuses wrong prices, so a live offer can't be changed to a higher offer price
    /// or lose one of its prices.
    @discardableResult
    func saveDraft(_ offer: MerchantOffer) -> Bool {
        var offer = offer
        let index = offers.firstIndex { $0.id == offer.id }
        offer.storedStatus = index.map { offers[$0].storedStatus } ?? .draft
        guard offer.draftPriceError == nil else { return false }
        guard let index else {
            offers.append(offer)
            return true
        }
        if offer.storedStatus == .live || offer.storedStatus == .pending {
            unsentEdits[offer.id] = offer == offers[index] ? nil : offer
        } else {
            offers[index] = offer
            unsentEdits[offer.id] = nil
        }
        return true
    }

    /// The photo or video picked in Add media (5.3). On a live or pending offer it is an unsent change.
    func attachMedia(_ media: OfferMedia, for id: UUID) {
        guard var edit = editableOffer(id: id) else { return }
        edit.media = media
        saveDraft(edit)
    }

    /// Changes the media of the offer itself (F13 takes it off when a post in review is deleted).
    func updateMedia(_ media: OfferMedia?, for id: UUID) {
        guard let index = offers.firstIndex(where: { $0.id == id }) else { return }
        // Unsent changes that still had the same photo follow it; otherwise the deleted photo
        // came back when they were submitted (review on #141).
        if let edit = unsentEdits[id], edit.media == offers[index].media { unsentEdits[id]?.media = media }
        offers[index].media = media
    }

    /// Sends the offer to the admin (screen 5.3, "Submit for review").
    @discardableResult
    func submit(id: UUID) -> Bool {
        guard let index = offers.firstIndex(where: { $0.id == id }),
              let edited = editableOffer(id: id), edited.isValid(), edited.media != nil else { return false }
        offers[index] = edited
        unsentEdits[id] = nil
        offers[index].storedStatus = .pending
        offers[index].rejectionReason = nil
        offers[index].submittedAt = .now
        return true
    }

    func delete(id: UUID) {
        offers.removeAll { $0.id == id && $0.storedStatus == .draft }
    }

    // MARK: Admin decisions (F07 – called by the admin review screens)

    func approve(id: UUID, publishTo discovery: DiscoveryStore) {
        guard let index = offers.firstIndex(where: { $0.id == id }) else { return }
        offers[index].storedStatus = .live
        let current = discovery.offers.first { $0.id == id }
        discovery.publish(offers[index].customerOffer(business: business, replacing: current))
    }

    func reject(id: UUID, reason: String) {
        guard let index = offers.firstIndex(where: { $0.id == id }) else { return }
        offers[index].storedStatus = .rejected
        offers[index].rejectionReason = reason
    }

    // MARK: Sample data (Figma: MerchantOffers_Mohamed_202303626)

    private static func sampleOffers() -> [MerchantOffer] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: today) ?? today }

        // The live machboos offer is the same one customers see (same id).
        var machboos = MerchantOffer(id: SampleData.machboos.id)
        machboos.title = SampleData.machboos.title
        machboos.category = .homeFood
        machboos.originalPrice = 6.000
        machboos.offerPrice = 4.800
        machboos.startDate = day(-5)
        machboos.endDate = calendar.startOfDay(for: SampleData.machboos.endsAt)
        machboos.terms = SampleData.machboos.terms
        machboos.media = OfferMedia(kind: .photo)
        machboos.storedStatus = .live
        machboos.submittedAt = day(-6)
        machboos.views = 412
        machboos.orders = 38

        var mahashi = MerchantOffer()
        mahashi.title = "Free mahashi with breakfast orders"
        mahashi.category = .breakfast
        mahashi.originalPrice = 1.500
        mahashi.offerPrice = 0
        mahashi.endDate = day(10)
        mahashi.terms = "With any breakfast order over BD 3"
        mahashi.media = OfferMedia(kind: .video, duration: 32)
        mahashi.storedStatus = .pending
        mahashi.submittedAt = .now

        var mathrooba = MerchantOffer()
        mathrooba.title = "Mathrooba pot for Ramadan"
        mathrooba.category = .homeFood
        mathrooba.originalPrice = 5.000
        mathrooba.endDate = day(30)

        var rangina = MerchantOffer()
        rangina.title = "Rangina tray, 2 for BD 5"
        rangina.category = .sweets
        rangina.originalPrice = 7.000
        rangina.offerPrice = 5.000
        rangina.endDate = day(7)
        rangina.terms = "Pickup only"
        rangina.media = OfferMedia(kind: .photo)
        rangina.storedStatus = .rejected
        rangina.rejectionReason = "Price in photo doesn't match."
        rangina.submittedAt = day(-1)

        return [machboos, mahashi, mathrooba, rangina]
    }
}
