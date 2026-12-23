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

    init(business: Business = SampleData.ummAli, sample: Bool = true) {
        self.business = business
        offers = sample ? Self.sampleOffers() : []
    }

    // MARK: Queries

    func offer(id: UUID) -> MerchantOffer? { offers.first { $0.id == id } }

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

    /// Live offers a reward campaign can be linked to (F10).
    func liveOffers(now: Date = .now) -> [MerchantOffer] {
        offers.filter { $0.status(at: now) == .live }.sorted { $0.endDate < $1.endDate }
    }

    // MARK: Actions

    /// Saves the form as a draft (screen 5.2, "Save draft").
    /// Editing a live or pending offer keeps its status until it is resubmitted.
    /// Refuses wrong prices, so a live offer can't be changed to a higher offer price
    /// or lose one of its prices.
    @discardableResult
    func saveDraft(_ offer: MerchantOffer) -> Bool {
        var offer = offer
        let index = offers.firstIndex { $0.id == offer.id }
        offer.storedStatus = index.map { offers[$0].storedStatus } ?? .draft
        guard offer.draftPriceError == nil else { return false }
        if let index {
            offers[index] = offer
        } else {
            offers.append(offer)
        }
        return true
    }

    func updateMedia(_ media: OfferMedia?, for id: UUID) {
        guard let index = offers.firstIndex(where: { $0.id == id }) else { return }
        offers[index].media = media
    }

    /// Sends the offer to the admin (screen 5.3, "Submit for review").
    @discardableResult
    func submit(id: UUID) -> Bool {
        guard let index = offers.firstIndex(where: { $0.id == id }),
              offers[index].isValid(), offers[index].media != nil else { return false }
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
        discovery.publish(offers[index].customerOffer(business: business))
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
