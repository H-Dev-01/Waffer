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
//  BE-6: when the app is live, submitted offers are in Firestore (offers/{id}) with their
//  photo or video on Cloudinary, and the admin's decision comes back live. Drafts and
//  unsent changes stay on this phone. In demo mode the sample offers are used, in memory.
//

import Foundation
import Observation
import OSLog
import FirebaseFirestore

@Observable
final class MerchantOfferStore {
    /// The seller's home business (the business account, F12).
    private(set) var business: Business
    private(set) var offers: [MerchantOffer]
    /// Saved changes to live and pending offers that were not sent for review yet. They are
    /// kept apart, so My offers and the admin keep showing the version that is live or in review.
    private var unsentEdits: [UUID: MerchantOffer] = [:]

    // Live data (BE-6)

    /// True once the seller side is signed in and shows Firestore instead of the samples.
    private(set) var isLive = false
    /// True until the first answer from Firestore, so an empty list isn't shown as "No offers yet".
    private(set) var isLoading = false
    /// Offers being sent for review now, by offer id.
    private(set) var uploads: [UUID: OfferUpload] = [:]
    /// What Firestore holds for this business.
    @ObservationIgnored private var documents: [SellerOfferDocument] = []
    /// Offers that were never submitted; they are only on this phone.
    @ObservationIgnored private var drafts: [MerchantOffer] = []
    /// The last upload of each offer, so "Try again" doesn't upload the same video twice.
    @ObservationIgnored private var finishedUploads: [UUID: (media: OfferMedia, links: OfferMediaLinks)] = [:]
    /// Pictures picked on this phone, shown until their copy from Cloudinary has loaded.
    @ObservationIgnored private var previews: [URL: Data] = [:]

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

    func discardEdits(id: UUID) {
        unsentEdits[id] = nil
        saveDraftsOnPhone()
    }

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
        defer { saveDraftsOnPhone() }
        guard let index else {
            offers.append(offer)
            return true
        }
        // Live, a rejected offer is in Firestore too, so its changes also wait here until they are sent.
        if offer.storedStatus == .live || offer.storedStatus == .pending || (isLive && offer.storedStatus == .rejected) {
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
        edit.media = isLive ? SellerDraftStorage(businessID: business.id).keepingVideo(media) : media
        saveDraft(edit)
    }

    /// Changes the media of the offer itself (F13 takes it off when a post in review is deleted).
    func updateMedia(_ media: OfferMedia?, for id: UUID) {
        guard let index = offers.firstIndex(where: { $0.id == id }) else { return }
        // Unsent changes that still had the same photo follow it; otherwise the deleted photo
        // came back when they were submitted (review on #141).
        if let edit = unsentEdits[id] {
            let old = offers[index].media
            let isSame = edit.media == old || (edit.media?.links != nil && edit.media?.links == old?.links)
            if isSame { unsentEdits[id]?.media = media }
        }
        offers[index].media = media
        if isLive {
            saveMediaOfWaitingOffer(media, id: id)
            saveDraftsOnPhone()
        }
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
        saveDraftsOnPhone()
    }

    // MARK: Live data (BE-6)

    /// Follows the seller's business and offers while the seller side is open.
    func follow() async {
        guard Backend.isLive else { return }
        let uid: String
        do { uid = try await Backend.ensureSignedIn() } catch {
            Backend.log.error("Offers stay on sample data: \(error.localizedDescription, privacy: .public)")
            return
        }
        var offersTask: Task<Void, Never>?
        defer { offersTask?.cancel() }
        let query = Backend.collection(FirestorePath.businesses).whereField("ownerUID", isEqualTo: uid)
        for await owned in Backend.listen(to: query, { snapshot in
            snapshot.documents.compactMap { document in
                (try? document.data(as: BusinessRecord.self)).map { (id: document.documentID, record: $0) }
            }
        }) {
            // An account without a business of its own (the demo seller) keeps Umm Ali's Kitchen.
            let found = owned.sorted { $0.id < $1.id }.lazy.compactMap { $0.record.business(id: $0.id) }.first
                ?? SampleData.ummAli
            if !isLive || found.id != business.id { startLive(with: found) } else { business = found }
            guard offersTask == nil || found.id != followedBusinessID else { continue }
            offersTask?.cancel()
            followedBusinessID = found.id
            offersTask = Task { [weak self] in await self?.followOffers(of: found) }
        }
    }

    @ObservationIgnored private var followedBusinessID: UUID?

    /// Replaces the samples, or another seller's offers, with this business's own.
    private func startLive(with business: Business) {
        self.business = business
        isLive = true
        isLoading = true
        documents = []
        (drafts, unsentEdits) = SellerDraftStorage(businessID: business.id).load()
        rebuildOffers()
    }

    private func followOffers(of business: Business) async {
        let query = Backend.collection(FirestorePath.offers)
            .whereField("businessID", isEqualTo: business.id.uuidString)
        for await documents in Backend.listen(to: query, { snapshot in
            snapshot.documents.compactMap { SellerOfferDocument($0) }
        }) {
            self.documents = documents
            isLoading = false
            rebuildOffers()
        }
    }

    private func rebuildOffers() {
        var result = SellerOfferDocument.merchantOffers(from: documents, business: business)
        for index in result.indices {
            guard let url = result[index].media?.photoURL, let data = previews[url] else { continue }
            result[index].media?.previewImageData = data
        }
        // A saved change that is the same as what was sent isn't an unsent change (Hasan's test on #146).
        for offer in result where uploads[offer.id] == nil && unsentEdits[offer.id]?.hasSameContent(as: offer) == true {
            unsentEdits[offer.id] = nil
        }
        let sentIDs = Set(result.map(\.id))
        offers = result + drafts.filter { !sentIDs.contains($0.id) }
    }

    /// Does nothing in demo mode, where drafts are kept in memory only.
    private func saveDraftsOnPhone() {
        guard isLive else { return }
        drafts = offers.filter { $0.storedStatus == .draft }
        SellerDraftStorage(businessID: business.id).save(drafts: drafts, edits: Array(unsentEdits.values))
    }

    /// Uploads the photo or video, then sends the offer to the admin. Nothing is lost when it
    /// fails: the draft or the unsent change stays, and trying again continues from there.
    func send(id: UUID) async throws(OfferSendError) {
        guard isLive else {
            guard submit(id: id) else { throw .incomplete }
            return
        }
        guard uploads[id] == nil, let sent = editableOffer(id: id), sent.isValid(), let media = sent.media else {
            throw .incomplete
        }
        let business = business
        var known = media.links
        if known == nil, let finished = finishedUploads[id], finished.media == media { known = finished.links }
        uploads[id] = OfferUpload(for: media)
        defer { uploads[id] = nil }
        do {
            let links: OfferMediaLinks
            if let known { links = known } else {
                links = try await media.upload { uploads[id]?.move(to: $0) }
                finishedUploads[id] = (media, links)
            }
            uploads[id]?.move(to: .sending)
            if let url = links.photoURL, let data = media.previewImageData { previews[url] = data }
            let current = documents.first { $0.id == id }
            let change = SellerOfferDocument.changesByOffer(documents)[id]
            let document = SellerOfferDocument.submission(of: sent, links: links, business: business,
                                                          current: current, change: change)
            // An older change to an offer that is no longer live is replaced by this one, so it can't come back.
            let outdated = change.flatMap { $0.id == document.id ? nil : $0.id }
            try await Self.save(document, offerID: id, replacing: current, removing: outdated)
            finishSending(sent, as: document, removed: outdated, business: business)
        } catch {
            Backend.log.error("Offer not sent: \(error.localizedDescription, privacy: .public)")
            throw OfferSendError(error)
        }
    }

    /// The offer and its post (F13, posts/{offer id}) are saved together: both or neither.
    /// A transaction, because it fails when there is no connection instead of waiting silently.
    private static func save(_ document: SellerOfferDocument, offerID: UUID,
                             replacing current: SellerOfferDocument?, removing outdated: UUID?) async throws {
        let offerReference = SellerOfferDocument.reference(document.id)
        let outdatedReference = outdated.map { SellerOfferDocument.reference($0) }
        let postReference = Backend.collection(FirestorePath.posts).document(offerID.uuidString)
        let hasNewMedia = current?.offer.photoURL != document.offer.photoURL
            || current?.fields.videoURL != document.fields.videoURL
        let post = MerchantPostUpload(document, offerID: offerID, isNew: current == nil,
                                      isShownAgain: hasNewMedia && document.replacesOfferID == nil)
        _ = try await Backend.db.runTransaction { transaction, errorPointer in
            do {
                try document.write(to: offerReference, in: transaction)
                try transaction.setData(from: post, forDocument: postReference, merge: true)
                if let outdatedReference { transaction.deleteDocument(outdatedReference) }
            } catch {
                errorPointer?.pointee = error as NSError
            }
            return nil
        }
    }

    /// Shows the sent offer at once; the listener then confirms it.
    private func finishSending(_ sent: MerchantOffer, as document: SellerOfferDocument, removed outdated: UUID?,
                               business: Business) {
        finishedUploads[sent.id] = nil
        guard business.id == self.business.id else { return }
        // Something may have been changed while the video uploaded: that stays as an unsent change.
        // Compared with what is saved on this phone, not with `offers`: the listener may already show
        // the sent version there, which looked like a change that wasn't sent (Hasan's test on #146).
        let saved = unsentEdits[sent.id] ?? drafts.first { $0.id == sent.id }
        unsentEdits[sent.id] = saved.flatMap { $0.hasSameContent(as: sent) ? nil : $0 }
        documents.removeAll { $0.id == document.id || $0.id == outdated }
        documents.append(document)
        drafts.removeAll { $0.id == sent.id }
        rebuildOffers()
        saveDraftsOnPhone()
    }

    /// F13 deleted (or brought back) the post of an offer that is still waiting for review.
    private func saveMediaOfWaitingOffer(_ media: OfferMedia?, id: UUID) {
        guard let document = SellerOfferDocument.changesByOffer(documents)[id] ?? documents.first(where: { $0.id == id }),
              document.offer.status == .pending else { return }
        let links = media?.links
        func value(_ value: Any?) -> Any { value ?? FieldValue.delete() }
        Backend.save("offer without its post") { batch in
            batch.updateData(["photoURL": value(links?.photoURL?.absoluteString),
                              "videoURL": value(links?.videoURL?.absoluteString),
                              "videoDuration": value(links?.videoURL == nil ? nil : media?.duration)],
                             forDocument: SellerOfferDocument.reference(document.id))
        }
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
