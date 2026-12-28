//
//  SellerOfferRecord.swift
//  Waffer
//
//  BE-6 – how a seller's offer is stored in Firestore.
//  Developer: Mohamed Aswad (202303626) · Tester: Ali Khalifa (202303526)
//
//  offers/{id} holds the shared OfferRecord that customers read (BE-0) and, in the same
//  document, the fields below, which only the seller (F05) and the admin (F07) need.
//
//  A change to an offer that customers already see is saved as a second document with
//  `replacesOfferID`. Customers keep the approved version until an admin approves the change;
//  approving copies it onto the first document and deletes the second one.
//

import Foundation
import FirebaseFirestore

nonisolated struct SellerOfferFields: Codable, Sendable, Hashable {
    /// BusinessCategory raw value, e.g. "Sweets".
    var category: String?
    /// The seller's video on Cloudinary; `OfferRecord.photoURL` is then its first frame.
    var videoURL: String?
    /// Seconds.
    var videoDuration: Double?
    /// Why the admin rejected it (written by F07).
    var rejectionReason: String?
    /// When the seller last sent it for review.
    var submittedAt: Date?
    /// The offers/{id} this change belongs to. Missing on a normal offer.
    var replacesOfferID: String?
}

/// One offers/{id} document as the seller and the admin read it.
nonisolated struct SellerOfferDocument: Sendable {
    let id: UUID
    var offer: OfferRecord
    var fields: SellerOfferFields

    init(id: UUID, offer: OfferRecord, fields: SellerOfferFields) {
        self.id = id
        self.offer = offer
        self.fields = fields
    }

    /// nil when the document isn't an offer this version of the app can read.
    init?(_ document: QueryDocumentSnapshot) {
        guard let id = UUID(uuidString: document.documentID),
              let offer = try? document.data(as: OfferRecord.self),
              let fields = try? document.data(as: SellerOfferFields.self) else { return nil }
        self.init(id: id, offer: offer, fields: fields)
    }

    var replacesOfferID: UUID? { fields.replacesOfferID.flatMap { UUID(uuidString: $0) } }

    /// Writes both parts into one document. The first write replaces what was there, so an old
    /// rejection reason or video link doesn't stay behind.
    func write(to reference: DocumentReference, in transaction: Transaction) throws {
        try transaction.setData(from: offer, forDocument: reference)
        try transaction.setData(from: fields, forDocument: reference, merge: true)
    }
}

/// The app models are main-actor types, so converting to and from them happens on the main actor.
@MainActor
extension SellerOfferDocument {
    static func reference(_ id: UUID) -> DocumentReference {
        Backend.collection(FirestorePath.offers).document(id.uuidString)
    }

    /// The offer as the seller and the admin see it. Offers saved before BE-6 have no category
    /// of their own and use the business's.
    func merchantOffer(business: Business) -> MerchantOffer {
        let calendar = Calendar.current
        var result = MerchantOffer(id: id)
        result.title = offer.title
        result.category = fields.category.flatMap(BusinessCategory.init(rawValue:)) ?? business.category
        result.originalPrice = offer.originalPrice
        result.offerPrice = offer.exactOfferPrice
            ?? offer.originalPrice * Double(100 - offer.discountPercent) / 100
        result.startDate = calendar.startOfDay(for: offer.startsAt ?? offer.createdAt)
        // `endsAt` is midnight after the last day, so a moment before it is still that day.
        result.endDate = calendar.startOfDay(for: offer.endsAt.addingTimeInterval(-1))
        result.terms = offer.terms
        result.pickupAvailable = offer.pickupAvailable
        let photoURL = offer.photoURL.flatMap { URL(string: $0) }
        if let videoURL = fields.videoURL.flatMap({ URL(string: $0) }) {
            result.media = OfferMedia(kind: .video, videoURL: videoURL, duration: fields.videoDuration, photoURL: photoURL)
        } else if let photoURL {
            result.media = OfferMedia(kind: .photo, photoURL: photoURL)
        }
        result.storedStatus = switch offer.status {
        case .pending: .pending
        case .approved: .live
        case .rejected: .rejected
        }
        result.rejectionReason = offer.status == .rejected ? fields.rejectionReason : nil
        result.submittedAt = fields.submittedAt ?? offer.createdAt
        return result
    }

    /// The seller's list: each offer once. While a change to a live offer waits for review (or
    /// was rejected), the offer shows the change and its status, and `hasLiveVersion` is true.
    static func merchantOffers(from documents: [SellerOfferDocument], business: Business) -> [MerchantOffer] {
        let changes = changesByOffer(documents)
        return documents.filter { $0.replacesOfferID == nil }.map { document in
            guard document.offer.status == .approved, let change = changes[document.id] else {
                return document.merchantOffer(business: business)
            }
            var offer = change.merchantOffer(business: business).withID(document.id)
            offer.hasLiveVersion = true
            return offer
        }
    }

    /// The newest waiting or rejected change of each offer.
    static func changesByOffer(_ documents: [SellerOfferDocument]) -> [UUID: SellerOfferDocument] {
        var changes: [UUID: SellerOfferDocument] = [:]
        for document in documents {
            guard let original = document.replacesOfferID, document.offer.status != .approved else { continue }
            if let other = changes[original],
               (other.fields.submittedAt ?? .distantPast) > (document.fields.submittedAt ?? .distantPast) { continue }
            changes[original] = document
        }
        return changes
    }

    /// The document that sends `offer` for review.
    /// - `current`: what offers/{offer.id} holds now, nil for a new offer.
    /// - `change`: the change that is already waiting or rejected, so it is replaced and not added twice.
    static func submission(of offer: MerchantOffer, links: OfferMediaLinks, business: Business,
                           current: SellerOfferDocument?, change: SellerOfferDocument?,
                           now: Date = .now) -> SellerOfferDocument {
        let customersVersion = current?.offer.offer(id: offer.id.uuidString, business: business)
        var record = OfferRecord(offer.customerOffer(business: business, replacing: customersVersion),
                                 photoURL: links.photoURL?.absoluteString,
                                 createdAt: current?.offer.createdAt ?? now)
        record.status = .pending
        let isChange = current?.offer.status == .approved
        let fields = SellerOfferFields(category: offer.category.rawValue,
                                       videoURL: links.videoURL?.absoluteString,
                                       videoDuration: links.videoURL == nil ? nil : offer.media?.duration,
                                       submittedAt: now,
                                       replacesOfferID: isChange ? offer.id.uuidString : nil)
        return SellerOfferDocument(id: isChange ? change?.id ?? UUID() : offer.id, offer: record, fields: fields)
    }

    /// Used by the admin (F07) when the offer was hidden while this change waited: the change goes back
    /// to the seller on the hidden offer, so nothing they wrote is lost and customers see neither.
    func returnedChange(reason: String?) -> [String: Any] {
        var changes = approvedChange
        changes["status"] = OfferRecord.Status.rejected.rawValue
        changes["rejectionReason"] = reason   // nil keeps the reason that is already there
        return changes
    }

    /// Used by the admin (F07) to approve a change: only what the seller can edit is copied onto
    /// the live offer, so its "Fresh today" tag and the number left stay as they are now.
    var approvedChange: [String: Any] {
        func value(_ value: Any?) -> Any { value ?? FieldValue.delete() }
        var changes: [String: Any] = [
            "title": offer.title, "itemName": offer.itemName,
            "originalPrice": offer.originalPrice, "discountPercent": offer.discountPercent,
            "exactOfferPrice": value(offer.exactOfferPrice),
            "startsAt": value(offer.startsAt.map(Timestamp.init(date:))), "endsAt": Timestamp(date: offer.endsAt),
            "symbol": offer.symbol, "pickupAvailable": offer.pickupAvailable,
            "badge": offer.badge, "terms": offer.terms,
            "category": value(fields.category),
            "submittedAt": value(fields.submittedAt.map(Timestamp.init(date:))),
            "status": OfferRecord.Status.approved.rawValue, "rejectionReason": FieldValue.delete(),
        ]
        // Without a photo or video the post was deleted while it waited (F13): the offer keeps its picture.
        if offer.photoURL != nil || fields.videoURL != nil {
            changes["photoURL"] = value(offer.photoURL)
            changes["videoURL"] = value(fields.videoURL)
            changes["videoDuration"] = value(fields.videoDuration)
        }
        return changes
    }
}
