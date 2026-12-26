//
//  MerchantPostStore.swift
//  Waffer
//
//  F13 – Merchant Posts and Insights
//  Developer: Mohamed Aswad (202303626) · Tester: Ali Khalifa (202303526)
//
//  The signed-in seller's reels and photos. An offer submitted with a photo or
//  video (F05) becomes a post here: In review, then Live once an admin approves
//  it (F07). Hiding or deleting a post also takes its reel out of the customer
//  feed (F02) through `ReelStore.setHidden`, and so does sending its offer back
//  to review, until an admin approves it again.
//

import Foundation
import Observation
import FirebaseFirestore

@Observable
final class MerchantPostStore {
    private(set) var posts: [MerchantPost]

    // Live data (BE-6)

    /// True once the seller side shows the posts and reels in Firestore instead of the samples.
    private(set) var isLive = false
    /// True until the first answer from Firestore.
    private(set) var isLoading = false
    @ObservationIgnored private var businessID: UUID?
    /// nil until the first answer arrives.
    @ObservationIgnored private var postRecords: [UUID: MerchantPostRecord]?
    @ObservationIgnored private var reelRecords: [UUID: ReelRecord]?
    /// The seller's offers as they were at the last change.
    @ObservationIgnored private var sellerOffers: [MerchantOffer] = []
    let stats: MerchantPageStats

    /// The last deleted post, kept so the toast can undo it.
    private(set) var lastDeleted: DeletedPost?
    /// The deleted post of each offer, to know if a new one still has the same picture.
    @ObservationIgnored private var deletedOfferPosts: [UUID: MerchantPost] = [:]
    /// Customer reels that belong to a post of their own, also after that post is deleted.
    private let ownReelIDs: Set<UUID>

    struct DeletedPost: Hashable {
        let post: MerchantPost
        let index: Int
        /// The photo or video taken off an offer that was still in review.
        let offerMedia: OfferMedia?
    }

    init(sample: Bool = true) {
        let posts = sample ? Self.samplePosts() : []
        self.posts = posts
        ownReelIDs = Set(posts.compactMap(\.reelID))
        stats = sample ? MerchantPageStats(views: 12_400, followers: 860, saves: 312) : MerchantPageStats()
    }

    // MARK: Queries

    func post(id: UUID) -> MerchantPost? { posts.first { $0.id == id } }

    func posts(of kind: MerchantPostKind) -> [MerchantPost] { posts.filter { $0.kind == kind } }

    /// The customer reel made from this post. A post from an approved offer finds it by the offer,
    /// but never takes the reel of another post for the same offer.
    func reel(for post: MerchantPost, in reels: ReelStore) -> Reel? {
        if let reelID = post.reelID { return reels.reel(id: reelID) }
        guard post.isFromOffer, !post.hasOldReel, let offerID = post.offerID else { return nil }
        return reels.reels.first { $0.offerID == offerID && !ownReelIDs.contains($0.id) }
    }

    func status(of post: MerchantPost, reels: ReelStore, moderation: ModerationStore) -> MerchantPostStatus {
        if post.isHiddenByAdmin { return .hiddenByAdmin }
        if let reel = reel(for: post, in: reels), isHiddenByAdmin(reel.id, moderation) { return .hiddenByAdmin }
        if post.isInReview { return .inReview }
        return post.isHiddenBySeller ? .hidden : .live
    }

    private func isHiddenByAdmin(_ reelID: UUID, _ moderation: ModerationStore) -> Bool {
        moderation.cases.contains { $0.target == .reel(reelID) && $0.resolution == .hidden }
    }

    // Likes, saves and comments customers add in Reels (F02) count on top of the post's own.

    func likes(of post: MerchantPost, reels: ReelStore) -> Int {
        guard !post.isLive, let reel = reel(for: post, in: reels) else { return post.likes }
        return post.likes + (reels.isLiked(reel) ? 1 : 0)
    }

    func saves(of post: MerchantPost, reels: ReelStore) -> Int {
        guard !post.isLive, let reel = reel(for: post, in: reels) else { return post.saves }
        return post.saves + (reels.isSaved(reel) ? 1 : 0)
    }

    /// Newest first.
    func comments(on post: MerchantPost, reels: ReelStore) -> [ReelComment] {
        (post.comments + (reel(for: post, in: reels)?.comments ?? [])).sorted { $0.date > $1.date }
    }

    /// Live, the reel's own count until its comments have loaded.
    func commentCount(on post: MerchantPost, reels: ReelStore) -> Int {
        max(comments(on: post, reels: reels).count, post.liveCommentCount ?? 0)
    }

    func newCommentCount(on post: MerchantPost, reels: ReelStore) -> Int {
        comments(on: post, reels: reels).filter { $0.date > post.commentsReadAt }.count
    }

    // MARK: Actions

    func markCommentsRead(postID: UUID) {
        guard let index = posts.firstIndex(where: { $0.id == postID }) else { return }
        posts[index].commentsReadAt = .now
        saveLive("read comments", posts[index]) { ["commentsReadAt": Timestamp(date: $0.commentsReadAt)] }
    }

    @discardableResult
    func setCaption(_ caption: String, postID: UUID) -> Bool {
        guard MerchantPost.captionError(caption) == nil,
              let index = posts.firstIndex(where: { $0.id == postID }) else { return false }
        posts[index].caption = caption.trimmingCharacters(in: .whitespacesAndNewlines)
        // Customers read the caption on the reel, so it changes there too.
        saveLive("caption", posts[index], reel: { ["caption": $0.caption] }) { ["caption": $0.caption] }
        return true
    }

    /// Hides a live post from the feed, or shows it again.
    /// Refused while the post is in review, or when an admin has hidden it.
    @discardableResult
    func setHidden(_ hidden: Bool, postID: UUID, reels: ReelStore, moderation: ModerationStore) -> Bool {
        guard let index = posts.firstIndex(where: { $0.id == postID }) else { return false }
        let status = status(of: posts[index], reels: reels, moderation: moderation)
        guard status == .live || status == .hidden else { return false }
        posts[index].isHiddenBySeller = hidden
        if isLive {
            saveLive("hidden post", posts[index], reel: { ["isHidden": $0.isHiddenBySeller] }) { ["isHidden": $0.isHiddenBySeller] }
            return true
        }
        if let reel = reel(for: posts[index], in: reels) { reels.setHidden(hidden, reelID: reel.id) }
        return true
    }

    /// Removes the post from the seller's page and the For you feed.
    /// `undoDelete` brings it back until the next delete, `clearUndo`, or a new post for its offer.
    func delete(postID: UUID, offers: MerchantOfferStore, reels: ReelStore) {
        guard let index = posts.firstIndex(where: { $0.id == postID }) else { return }
        let post = posts.remove(at: index)
        var media: OfferMedia?
        if isLive {
            // Marked as deleted and hidden from every customer in one save. The reel itself stays
            // hidden, because only staff may publish one again (BE-7), so Undo can bring it back.
            saveLive("deleted post", post, reel: { _ in ["isHidden": true] }) { _ in ["isDeleted": true] }
            if post.isInReview, let offerID = post.offerID {
                media = offers.offer(id: offerID)?.media
                offers.updateMedia(nil, for: offerID)
            }
            lastDeleted = DeletedPost(post: post, index: index, offerMedia: media)
            return
        }
        if let reel = reel(for: post, in: reels) { reels.setHidden(true, reelID: reel.id) }
        if post.isFromOffer, let offerID = post.offerID {
            deletedOfferPosts[offerID] = post
            if post.isInReview {
                // Take the photo or video off the offer, so approving it doesn't publish the reel.
                media = offers.offer(id: offerID)?.media
                offers.updateMedia(nil, for: offerID)
            }
        }
        lastDeleted = DeletedPost(post: post, index: index, offerMedia: media)
    }

    func undoDelete(offers: MerchantOfferStore, reels: ReelStore, moderation: ModerationStore) {
        guard let deleted = lastDeleted else { return }
        lastDeleted = nil
        posts.insert(deleted.post, at: min(deleted.index, posts.count))
        if let offerID = deleted.post.offerID {
            deletedOfferPosts[offerID] = nil
            if let media = deleted.offerMedia { offers.updateMedia(media, for: offerID) }
        }
        if isLive {
            // A reel that an admin had hidden stays hidden.
            saveLive("restored post", deleted.post,
                     reel: { ["isHidden": $0.isHiddenBySeller || $0.isHiddenByAdmin] }) { _ in ["isDeleted": false] }
            return
        }
        updateReel(of: deleted.post, reels: reels, moderation: moderation)
    }

    /// Customers see the post's reel only while the post is live.
    private func updateReel(of post: MerchantPost, reels: ReelStore, moderation: ModerationStore) {
        guard let reel = reel(for: post, in: reels) else { return }
        let isHidden = post.isInReview || post.isHiddenBySeller || isHiddenByAdmin(reel.id, moderation)
        if reel.isHidden != isHidden { reels.setHidden(isHidden, reelID: reel.id) }
    }

    func clearUndo() { lastDeleted = nil }

    // MARK: Posts made from offers (F05)

    /// Adds the photo or video of each submitted offer and follows the admin's decision.
    /// The sample offers have no picture, so only the seller's own uploads are added.
    /// WafferApp calls it after every change to the offers, so a reel leaves the feed as soon
    /// as its offer goes back to review, even if the seller doesn't open Posts.
    func sync(with offers: MerchantOfferStore, reels: ReelStore, moderation: ModerationStore, now: Date = .now) {
        if offers.isLive {
            sellerOffers = offers.offers
            rebuildPosts()
            return
        }
        for offer in offers.offers {
            let index = posts.firstIndex { $0.isFromOffer && $0.offerID == offer.id }
            switch offer.status(at: now) {
            case .pending:
                guard let media = offer.media, media.previewImageData != nil else { continue }
                var post = index.map { posts[$0] }
                    ?? MerchantPost(id: UUID(), kind: .photo, caption: offer.title, postedAt: offer.submittedAt ?? now)
                Self.apply(media, of: offer, to: &post)
                post.isInReview = true
                if let index {
                    posts[index] = post
                } else {
                    if let deleted = deletedOfferPosts.removeValue(forKey: offer.id),
                       reels.reels.contains(where: { $0.offerID == offer.id }) {
                        post.hasOldReel = deleted.hasOldReel || deleted.imageData != post.imageData
                            || deleted.videoURL != post.videoURL
                    }
                    posts.insert(post, at: 0)
                    // The offer has a new post now, so undoing the old delete would show it twice.
                    if let deleted = lastDeleted?.post, deleted.isFromOffer, deleted.offerID == offer.id { clearUndo() }
                }
                updateReel(of: post, reels: reels, moderation: moderation)
            case .live:
                // A post is always added while its offer is in review, so there is nothing to add here.
                guard let index, posts[index].isInReview else { continue }
                posts[index].isInReview = false
                posts[index].postedAt = now
                updateReel(of: posts[index], reels: reels, moderation: moderation)
            case .rejected, .draft:
                // Back in My offers until the seller edits and resubmits it. Its reel stays hidden.
                if let index { posts.remove(at: index) }
            case .expired:
                continue
            }
        }
    }

    // MARK: Live data (BE-6)

    /// Follows one business's posts and reels while the seller side is open.
    func follow(businessID: UUID) async {
        guard Backend.isLive, (try? await Backend.ensureSignedIn()) != nil else { return }
        if !isLive || self.businessID != businessID {
            isLive = true
            isLoading = true
            self.businessID = businessID
            postRecords = nil
            reelRecords = nil
            posts = []
            lastDeleted = nil
        }
        async let posts: Void = followPosts(of: businessID)
        async let reels: Void = followReels(of: businessID)
        _ = await (posts, reels)
    }

    private func followPosts(of businessID: UUID) async {
        let query = Backend.collection(FirestorePath.posts).whereField("businessID", isEqualTo: businessID.uuidString)
        for await records in Backend.listen(to: query, { snapshot in
            snapshot.documents.compactMap { document -> (UUID, MerchantPostRecord)? in
                guard let id = UUID(uuidString: document.documentID),
                      let record = try? document.data(as: MerchantPostRecord.self) else { return nil }
                return (id, record)
            }
        }) {
            guard self.businessID == businessID else { return }
            postRecords = Dictionary(records, uniquingKeysWith: { first, _ in first })
            rebuildPosts()
        }
    }

    private func followReels(of businessID: UUID) async {
        let query = Backend.collection(FirestorePath.reels).whereField("businessID", isEqualTo: businessID.uuidString)
        for await records in Backend.listen(to: query, { snapshot in
            snapshot.documents.compactMap { document -> (UUID, ReelRecord)? in
                guard let id = UUID(uuidString: document.documentID),
                      let record = try? document.data(as: ReelRecord.self) else { return nil }
                return (id, record)
            }
        }) {
            guard self.businessID == businessID else { return }
            reelRecords = Dictionary(records, uniquingKeysWith: { first, _ in first })
            rebuildPosts()
        }
    }

    private func rebuildPosts() {
        guard isLive, let postRecords, let reelRecords else { return }
        isLoading = false
        posts = MerchantPostBuilder.posts(records: postRecords, reels: reelRecords, offers: sellerOffers)
    }

    /// Saves fields of a post and, when it is already shown to customers, of its reel: both or
    /// neither. Does nothing in demo mode.
    private func saveLive(_ what: String, _ post: MerchantPost,
                          reel reelFields: ((MerchantPost) -> [String: Any])? = nil,
                          fields: (MerchantPost) -> [String: Any]) {
        guard isLive, let businessID else { return }
        // A reel from before BE-6 gets its post document here, so the owner is always written.
        var postFields = fields(post)
        postFields["businessID"] = businessID.uuidString
        if let offerID = post.offerID { postFields["offerID"] = offerID.uuidString }
        Backend.save(what) { batch in
            batch.setData(postFields, forDocument: Backend.collection(FirestorePath.posts).document(post.id.uuidString),
                          merge: true)
            if let reelFields, let reelID = post.reelID {
                batch.updateData(reelFields(post),
                                 forDocument: Backend.collection(FirestorePath.reels).document(reelID.uuidString))
            }
        }
    }

    private static func apply(_ media: OfferMedia, of offer: MerchantOffer, to post: inout MerchantPost) {
        post.kind = media.kind == .video ? .reel : .photo
        post.imageData = media.previewImageData
        post.videoURL = media.videoURL
        post.duration = media.duration
        post.symbol = offer.category.symbol
        post.offerID = offer.id
        post.isFromOffer = true
    }

    // MARK: Sample data (Figma: MerchantPosts, MerchantPhotos, ReelInsights, PhotoInsights)

    private static func samplePosts() -> [MerchantPost] {
        let now = Date.now
        func daysAgo(_ days: Double) -> Date { now.addingTimeInterval(-days * 86_400) }

        func reel(_ number: Int, _ caption: String, _ image: String, days: Double, seconds: TimeInterval,
                  views: Int, likes: Int, saves: Int, shares: Int) -> MerchantPost {
            var post = MerchantPost(id: .sample(number), kind: .reel, caption: caption, postedAt: daysAgo(days))
            post.imageName = "Posts/\(image)"
            post.duration = seconds
            post.views = views
            post.likes = likes
            post.saves = saves
            post.shares = shares
            post.topShareChannel = shares > 0 ? "WhatsApp" : nil
            return post
        }
        func photo(_ number: Int, _ caption: String, _ image: String, days: Double,
                   views: Int, likes: Int, saves: Int, shares: Int) -> MerchantPost {
            var post = reel(number, caption, image, days: days, seconds: 0,
                            views: views, likes: likes, saves: saves, shares: shares)
            post.kind = .photo
            post.duration = nil
            return post
        }

        // Reels. The first one is the machboos reel customers see in For you (F02).
        var machboos = reel(401, "Fresh machboos straight from the pot", "machboos", days: 6, seconds: 42,
                            views: 2_412, likes: 318, saves: 96, shares: 41)
        machboos.viewsTrendPercent = 18
        machboos.newSavesThisWeek = 12
        machboos.offerID = SampleData.machboos.id
        machboos.offerOpens = 128
        machboos.reelID = .sample(102)
        machboos.comments = sampleComments(now: now)
        machboos.commentsReadAt = daysAgo(1)

        var mathrooba = reel(402, "How we make mathrooba", "mathrooba", days: 9, seconds: 51,
                             views: 1_800, likes: 214, saves: 38, shares: 17)
        mathrooba.viewsTrendPercent = 6
        mathrooba.newSavesThisWeek = 4

        var friday = reel(403, "Behind the scenes: Friday orders", "waraq-enab", days: 0.1, seconds: 35,
                          views: 0, likes: 0, saves: 0, shares: 0)
        friday.isInReview = true

        var eid = reel(404, "Packing 20 trays for Eid", "saffron-tray", days: 14, seconds: 58,
                       views: 3_100, likes: 402, saves: 41, shares: 36)
        eid.viewsTrendPercent = -4
        eid.newSavesThisWeek = 3

        var mahashi = reel(405, "Mahashi in 30 seconds", "mahashi", days: 18, seconds: 30,
                           views: 960, likes: 121, saves: 14, shares: 9)
        mahashi.viewsTrendPercent = 2

        var saffron = reel(406, "Saffron, the secret ingredient", "court", days: 24, seconds: 27,
                           views: 412, likes: 36, saves: 5, shares: 2)
        saffron.isHiddenBySeller = true

        // Photos
        var tray = photo(411, "Machboos tray, ready for Friday pickup", "machboos", days: 6,
                         views: 1_204, likes: 318, saves: 72, shares: 19)
        tray.viewsTrendPercent = 9
        tray.newSavesThisWeek = 6
        tray.offerID = SampleData.machboos.id
        tray.offerOpens = 54

        // In review again after a change, so it keeps the likes it already had.
        var dateBites = photo(415, "Date bites with nuts and sesame", "date-bites", days: 13,
                              views: 530, likes: 140, saves: 12, shares: 6)
        dateBites.isInReview = true

        return [
            machboos, mathrooba, friday, eid, mahashi, saffron,
            tray,
            photo(412, "Mathrooba with a cup of custard", "mathrooba", days: 8, views: 760, likes: 204, saves: 14, shares: 8),
            photo(413, "Mahashi box for the family", "mahashi", days: 10, views: 610, likes: 156, saves: 9, shares: 5),
            photo(414, "Waraq enab with pomegranate", "waraq-enab", days: 12, views: 402, likes: 97, saves: 4, shares: 3),
            dateBites,
            photo(416, "Saffron tray with pistachio", "saffron-tray", days: 15, views: 351, likes: 88, saves: 3, shares: 2),
            photo(417, "The old courtyard where it all started", "court", days: 19, views: 290, likes: 61, saves: 2, shares: 1),
            photo(418, "Rangina, fresh this morning", "rangina", days: 22, views: 214, likes: 45, saves: 1, shares: 1),
            photo(419, "Ramadhan box, packed and ready", "ramadhan-box", days: 27, views: 180, likes: 33, saves: 1, shares: 0),
        ]
    }

    /// 23 comments; with the one on the customer reel (F02) that makes 24, of which 3 are new.
    private static func sampleComments(now: Date) -> [ReelComment] {
        let comments: [(author: String, text: String, hoursAgo: Double)] = [
            ("Maryam", "Is it available on Friday?", 3),
            ("Yousif", "Looks so good, ordering now", 9),
            ("Huda", "The daqoos with it is perfect", 26),
            ("Khalid", "Can I order for ten people?", 30),
            ("Latifa", "My kids finished the whole tray", 33),
            ("Sara", "How many people does one tray feed?", 37),
            ("Isa", "Picked mine up hot, thank you", 41),
            ("Reem", "Do you make it with fish too?", 46),
            ("Jassim", "Tastes like my grandmother's", 50),
            ("Amna", "Less spicy option please", 55),
            ("Ahmed", "Best lunch this week", 60),
            ("Zainab", "The rice is perfect", 66),
            ("Salman", "Sharing with the whole family", 71),
            ("Dana", "Please bring back the Thursday offer", 78),
            ("Mariam", "Ordered twice already", 84),
            ("Faisal", "What time can I collect?", 90),
            ("Noora", "So generous with the chicken", 97),
            ("Hassan", "Worth the drive to Muharraq", 104),
            ("Shaikha", "Love the packaging", 111),
            ("Adel", "Five stars", 118),
            ("Layla", "The best in Bahrain", 124),
            ("Omar", "Is the pot made every day?", 131),
            ("Eman", "Can't wait to try it", 138),
        ]
        return comments.map {
            ReelComment(author: $0.author, text: $0.text, date: now.addingTimeInterval(-$0.hoursAgo * 3600))
        }
    }
}
