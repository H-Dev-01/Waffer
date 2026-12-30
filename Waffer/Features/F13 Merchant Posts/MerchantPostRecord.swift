//
//  MerchantPostRecord.swift
//  Waffer
//
//  BE-6 – how a seller's post is stored in Firestore.
//  Developer: Mohamed Aswad (202303626) · Tester: Ali Khalifa (202303526)
//
//  posts/{id} has the same id as its offer (offers/{id}) and as the reel customers see
//  (reels/{id}, made by F07 when the offer is approved). It is written together with the
//  offer. Likes, saves and comments are read from the reel, so the seller sees real counts.
//  A reel made before BE-6 has no post yet; one is added when the seller changes it.
//

import Foundation

/// Every field is optional except the business, so a document with one changed field can be read.
nonisolated struct MerchantPostRecord: Codable, Sendable {
    /// businesses/{id}
    var businessID: String
    /// offers/{id}
    var offerID: String?
    /// "reel" or "photo" (MerchantPostKind).
    var kind: String?
    var photoURL: String?
    var videoURL: String?
    /// Seconds.
    var duration: Double?
    var symbol: String?
    /// The seller's own caption; without one the post shows the reel's or the offer's title.
    var caption: String?
    /// Hidden from the feed by the seller.
    var isHidden: Bool?
    /// Deleted by the seller. The document stays, so the reel can't come back as a new post.
    var isDeleted: Bool?
    var commentsReadAt: Date?
    var createdAt: Date?
}

/// What submitting an offer writes to its post. Merged into the document, so the seller's
/// caption and Hide stay when only the offer's text or price changed.
nonisolated struct MerchantPostUpload: Encodable, Sendable {
    let businessID: String
    let offerID: String
    let kind: String
    let photoURL: String?
    let videoURL: String?
    let duration: Double?
    let symbol: String
    /// Set for a new offer only.
    let createdAt: Date?
    /// The seller deleted the post while the offer waited and now sends a new photo or video.
    /// For an offer that is already live this waits until the admin approves it (`ReelStore.updateReel`).
    let isShownAgain: Bool

    init(_ document: SellerOfferDocument, offerID: UUID, isNew: Bool, isShownAgain: Bool) {
        businessID = document.offer.businessID
        self.offerID = offerID.uuidString
        kind = document.fields.videoURL == nil ? "photo" : "reel"
        photoURL = document.offer.photoURL
        videoURL = document.fields.videoURL
        duration = document.fields.videoDuration
        symbol = document.offer.symbol
        createdAt = isNew ? document.fields.submittedAt : nil
        self.isShownAgain = isShownAgain
    }

    private enum CodingKeys: String, CodingKey {
        case businessID, offerID, kind, photoURL, videoURL, duration, symbol, createdAt, isHidden, isDeleted
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(businessID, forKey: .businessID)
        try container.encode(offerID, forKey: .offerID)
        try container.encode(kind, forKey: .kind)
        // Written even when nil (as null), so a photo doesn't keep the link of an older video.
        try container.encode(photoURL, forKey: .photoURL)
        try container.encode(videoURL, forKey: .videoURL)
        try container.encode(duration, forKey: .duration)
        try container.encode(symbol, forKey: .symbol)
        try container.encodeIfPresent(createdAt, forKey: .createdAt)
        if isShownAgain {
            try container.encode(false, forKey: .isHidden)
            try container.encode(false, forKey: .isDeleted)
        }
    }
}

/// The app models are main-actor types, so the posts are put together on the main actor.
@MainActor
enum MerchantPostBuilder {
    /// The seller's posts, newest first, from their posts, the reels customers see and the offers.
    static func posts(records: [UUID: MerchantPostRecord], reels: [UUID: ReelRecord],
                      offers: [MerchantOffer]) -> [MerchantPost] {
        let offersByID = Dictionary(offers.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        // Oldest first, so the same reel is always picked when an offer has two.
        let reelIDs = reels.keys.sorted { (reels[$0]?.createdAt ?? .now) < (reels[$1]?.createdAt ?? .now) }
        var usedReelIDs = Set<UUID>()
        var result: [MerchantPost] = []

        for (id, record) in records {
            let offerID = record.offerID.flatMap { UUID(uuidString: $0) }
            // The sample offers' reels (ReelSeeder) have an id of their own.
            let reelID = reels[id] != nil ? id : reelIDs.first { record.offerID != nil && reels[$0]?.offerID == record.offerID }
            if let reelID { usedReelIDs.insert(reelID) }
            guard record.isDeleted != true else { continue }
            let offer = offerID.flatMap { offersByID[$0] }
            if let post = post(id: id, record: record, reelID: reelID, reel: reelID.flatMap { reels[$0] },
                               offerID: offerID, offer: offer) { result.append(post) }
        }
        var usedPostIDs = Set(records.keys)
        for id in reelIDs where !usedReelIDs.contains(id) {
            guard let reel = reels[id] else { continue }
            let offerID = reel.offerID.flatMap { UUID(uuidString: $0) }
            // The offer's id, like every other post, so a change to the offer later finds this post.
            let postID = offerID.flatMap { usedPostIDs.insert($0).inserted ? $0 : nil } ?? id
            if let post = post(id: postID, record: nil, reelID: id, reel: reel, offerID: offerID,
                               offer: offerID.flatMap { offersByID[$0] }) { result.append(post) }
        }
        return result.sorted { $0.postedAt == $1.postedAt ? $0.id.uuidString < $1.id.uuidString : $0.postedAt > $1.postedAt }
    }

    private static func post(id: UUID, record: MerchantPostRecord?, reelID: UUID?, reel: ReelRecord?,
                             offerID: UUID?, offer: MerchantOffer?) -> MerchantPost? {
        // Until its first approval a post follows its offer: a rejected offer is back in My
        // offers, and one without a photo has nothing to show.
        if reel == nil, offer?.status() != .pending || offer?.media == nil { return nil }

        // Customers see the reel, so the seller sees the same picture. Before that, the offer's.
        let photoURL = reel.map(\.photoURL) ?? record?.photoURL
        let videoURL = reel.map(\.videoURL) ?? record?.videoURL
        let caption = record?.caption ?? reel?.caption ?? offer?.title ?? ""
        var post = MerchantPost(id: id, kind: videoURL == nil ? .photo : .reel, caption: caption,
                                postedAt: reel?.createdAt ?? record?.createdAt ?? offer?.submittedAt ?? .now)
        post.photoURL = photoURL.flatMap { URL(string: $0) }
        post.videoURL = videoURL.flatMap { URL(string: $0) }
        if reel == nil { post.imageData = offer?.media?.previewImageData }
        post.duration = record?.duration
        post.symbol = reel?.symbol ?? record?.symbol ?? "fork.knife"
        post.offerID = offerID
        post.reelID = reelID
        post.isFromOffer = offerID != nil
        post.isInReview = reel == nil
        post.isHiddenBySeller = record?.isHidden == true
        // The seller's Hide is saved in the post. A reel that is hidden without it was hidden by an admin.
        post.isHiddenByAdmin = reel?.isHidden == true && !post.isHiddenBySeller
        post.likes = max(reel?.likes ?? 0, 0)
        post.saves = max(reel?.saves ?? 0, 0)
        post.liveCommentCount = max(reel?.commentCount ?? 0, 0)
        post.commentsReadAt = record?.commentsReadAt ?? .distantPast
        return post
    }
}
