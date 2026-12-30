//
//  ReelStore.swift
//  Waffer
//
//  F02 – Deals Reels Viewing and Linked-Offer Navigation
//  Developer: Hasan Abbas (202305766) · Tester: Husain Jaafar (202303186)
//
//  Short videos, each linked to one home business and one offer. Reels come
//  from offers approved by an admin (F05 -> F07); customers like, comment,
//  save, share, follow and report them. Hidden reels (F07) are not shown.
//  BE-3: when the app is live, reels, likes, saves, follows and comments are in
//  Firestore with live updates, and videos are on Cloudinary. In demo mode (or
//  before reels are seeded) the sample reels are kept.
//

import Foundation
import Observation
import OSLog
import FirebaseAuth
import FirebaseFirestore

/// Plain data, saved as JSON, so it is nonisolated (the target defaults to MainActor).
nonisolated struct ReelComment: Identifiable, Hashable, Codable {
    var id = UUID()
    let author: String
    let text: String
    let date: Date
    /// users/{uid} of the customer who wrote it; nil for sample comments and comments kept on this phone.
    var authorUID: String?
}

struct Reel: Identifiable, Hashable {
    let id: UUID
    var business: Business
    var offerID: UUID?
    var offerChip: String           // "1+1 · Luqaimat Lulu"
    var caption: String
    var symbol: String              // artwork until the seller's video is available
    var videoURL: URL?              // a seller's uploaded video (F05)
    var imageData: Data?            // their photo, or a frame from their video
    var photoURL: URL?              // the same picture on Cloudinary (BE-3)
    var likes: Int                  // live reels: everyone's likes; sample reels: without the customer's own
    var comments: [ReelComment]
    var liveCommentCount: Int?      // set for reels from Firestore, whose comments load when opened
    var postedAt: Date
    var isHidden = false            // hidden by an admin (F07)

    /// True for reels that come from Firestore.
    var isLive: Bool { liveCommentCount != nil }
    var commentCount: Int { liveCommentCount ?? comments.count }
    var audioLine: String { "Original audio · \(business.name)" }
    var shareText: String { "\(caption) – \(business.name) on Waffer" }
}

extension URL {
    /// A seller's video is a file on the phone (F05). False when that file is gone,
    /// so Reels and the admin review show the poster frame instead of a broken player.
    var isPlayableMedia: Bool {
        !isFileURL || FileManager.default.fileExists(atPath: path(percentEncoded: false))
    }
}

@Observable
final class ReelStore {
    private(set) var reels: [Reel]
    private(set) var likedIDs: Set<UUID>
    private(set) var savedIDs: Set<UUID>
    private(set) var followedBusinessIDs: Set<UUID>
    /// The customer's own comments by reel ID, kept between launches.
    @ObservationIgnored private var postedComments: [String: [ReelComment]]

    private let defaults: UserDefaults
    private enum Keys {
        static let followed = "reels.followedBusinesses"
        static let saved = "reels.saved"
        static let liked = "reels.liked"
        static let comments = "reels.comments"
    }

    init(reels: [Reel] = ReelStore.sampleReels(), defaults: UserDefaults = .standard) {
        let posted = Self.loadComments(from: defaults)
        self.reels = reels.map { reel in
            var reel = reel
            reel.comments = ((posted[reel.id.uuidString] ?? []) + reel.comments).sorted { $0.date > $1.date }
            return reel
        }
        self.defaults = defaults
        postedComments = posted
        followedBusinessIDs = Self.loadIDs(forKey: Keys.followed, from: defaults)
        savedIDs = Self.loadIDs(forKey: Keys.saved, from: defaults)
        likedIDs = Self.loadIDs(forKey: Keys.liked, from: defaults)

        // Starts after the app's init has run Backend.configure(), so `Backend.isLive` is known.
        // Does nothing in demo mode, previews and tests.
        Task { [weak self] in await self?.follow() }
    }

    private static func loadIDs(forKey key: String, from defaults: UserDefaults) -> Set<UUID> {
        Set((defaults.stringArray(forKey: key) ?? []).compactMap(UUID.init(uuidString:)))
    }

    private static func loadComments(from defaults: UserDefaults) -> [String: [ReelComment]] {
        guard let data = defaults.data(forKey: Keys.comments) else { return [:] }
        return (try? JSONDecoder().decode([String: [ReelComment]].self, from: data)) ?? [:]
    }

    private func persist(_ ids: Set<UUID>, forKey key: String) {
        defaults.set(ids.map(\.uuidString), forKey: key)
    }

    // MARK: Feeds (2.1, 2.2)

    /// Newest first; hidden reels are never shown.
    var forYou: [Reel] { reels.filter { !$0.isHidden }.sorted { $0.postedAt > $1.postedAt } }

    var following: [Reel] { forYou.filter { followedBusinessIDs.contains($0.business.id) } }

    var savedReels: [Reel] { forYou.filter { savedIDs.contains($0.id) } }

    func reel(id: UUID) -> Reel? { reels.first { $0.id == id } }

    /// Up to four businesses with reels that the customer doesn't follow yet (Following empty state, 2.2).
    var suggestedBusinesses: [Business] {
        var seen = Set<UUID>()
        let notFollowed = forYou.map(\.business).filter { !isFollowing($0) && seen.insert($0.id).inserted }
        return Array(notFollowed.prefix(4))
    }

    // MARK: Actions (2.1)

    func isLiked(_ reel: Reel) -> Bool { likedIDs.contains(reel.id) }
    func isSaved(_ reel: Reel) -> Bool { savedIDs.contains(reel.id) }
    func isFollowing(_ business: Business) -> Bool { followedBusinessIDs.contains(business.id) }

    func likeCount(_ reel: Reel) -> Int {
        reel.isLive ? max(reel.likes, isLiked(reel) ? 1 : 0) : reel.likes + (isLiked(reel) ? 1 : 0)
    }

    func toggleLike(_ reel: Reel) {
        if reel.isLive { return setLiked(!isLiked(reel), reel) }
        if likedIDs.contains(reel.id) { likedIDs.remove(reel.id) } else { likedIDs.insert(reel.id) }
        persist(likedIDs, forKey: Keys.liked)
    }

    /// Double-tap only ever likes.
    func like(_ reel: Reel) {
        guard !likedIDs.contains(reel.id) else { return }
        if reel.isLive { return setLiked(true, reel) }
        likedIDs.insert(reel.id)
        persist(likedIDs, forKey: Keys.liked)
    }

    func toggleSave(_ reel: Reel) {
        if reel.isLive { return setSaved(!isSaved(reel), reel) }
        if savedIDs.contains(reel.id) { savedIDs.remove(reel.id) } else { savedIDs.insert(reel.id) }
        persist(savedIDs, forKey: Keys.saved)
    }

    func toggleFollow(_ business: Business) {
        if Backend.isLive { return setFollowing(!isFollowing(business), business) }
        if followedBusinessIDs.contains(business.id) {
            followedBusinessIDs.remove(business.id)
        } else {
            followedBusinessIDs.insert(business.id)
        }
        persist(followedBusinessIDs, forKey: Keys.followed)
    }

    /// Posts a comment (2.3) and keeps it between launches. Returns false for empty text.
    @discardableResult
    func addComment(_ text: String, to reelID: UUID, author: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let index = reels.firstIndex(where: { $0.id == reelID }) else { return false }
        let comment = ReelComment(author: author, text: String(trimmed.prefix(300)), date: .now)
        if reels[index].isLive { return saveComment(comment, to: reelID) }
        reels[index].comments.insert(comment, at: 0)
        postedComments[reelID.uuidString, default: []].insert(comment, at: 0)
        persistComments()
        return true
    }

    private func persistComments() {
        guard let data = try? JSONEncoder().encode(postedComments) else { return }
        defaults.set(data, forKey: Keys.comments)
    }

    /// True for the customer's own comment: they can delete it, and report anyone else's (2.3).
    func isOwnComment(_ comment: ReelComment, on reelID: UUID) -> Bool {
        if let authorUID = comment.authorUID { return authorUID == userID }
        return postedComments[reelID.uuidString]?.contains { $0.id == comment.id } ?? false
    }

    /// Deletes the customer's own comment for everyone. Someone else's comment is never deleted.
    func deleteComment(_ comment: ReelComment, from reelID: UUID) {
        guard isOwnComment(comment, on: reelID), let reel = self.reel(id: reelID) else { return }
        guard reel.isLive else { return removeLocalComment(comment.id, from: reelID) }
        Backend.save("deleted comment") { batch in
            batch.deleteDocument(Self.commentDocument(comment.id, on: reelID))
            batch.updateData(["commentCount": FieldValue.increment(Int64(-1))], forDocument: Self.document(reelID))
        }
    }

    private func removeLocalComment(_ commentID: UUID, from reelID: UUID) {
        guard let index = reels.firstIndex(where: { $0.id == reelID }) else { return }
        reels[index].comments.removeAll { $0.id == commentID }
        postedComments[reelID.uuidString]?.removeAll { $0.id == commentID }
        persistComments()
    }

    // MARK: Admin (F07) and sellers (F05)

    /// `byStaff`: an admin hid it after a report (F07). The rules (BE-7) then stop the
    /// seller from showing it again; only staff can clear `hiddenByStaff`.
    func setHidden(_ hidden: Bool, reelID: UUID, byStaff: Bool = false) {
        guard let index = reels.firstIndex(where: { $0.id == reelID }) else { return }
        if reels[index].isLive {
            var fields: [String: Any] = ["isHidden": hidden]
            if byStaff { fields["hiddenByStaff"] = hidden }
            Backend.save("hidden reel") { batch in
                batch.updateData(fields, forDocument: Self.document(reelID))
            }
        }
        reels[index].isHidden = hidden
    }

    /// Hides a reported comment from every customer.
    func hideComment(_ commentID: UUID, on reelID: UUID) {
        guard let reel = self.reel(id: reelID) else { return }
        guard reel.isLive else { return removeLocalComment(commentID, from: reelID) }
        // If its author already deleted the comment, the server refuses both changes and the count stays right.
        Backend.save("hidden comment") { batch in
            batch.updateData(["isHidden": true], forDocument: Self.commentDocument(commentID, on: reelID))
            batch.updateData(["commentCount": FieldValue.increment(Int64(-1))], forDocument: Self.document(reelID))
        }
    }

    /// Creates a reel from an approved offer that has a photo or video.
    /// A video's first frame is kept as its poster for the feed and the Saved reels grid.
    /// `photoURL` is the offer's photo when it is already on Cloudinary.
    func publishReel(for offer: MerchantOffer, business: Business, photoURL: URL? = nil) {
        guard let media = offer.media, !reels.contains(where: { $0.offerID == offer.id }) else { return }
        // The offer's id is also the reel's id, so approving twice can't make two reels.
        let reel = Reel(id: offer.id, business: business, offerID: offer.id,
                        offerChip: "\(offer.badge.capitalized) · \(business.name)",
                        caption: Self.caption(title: offer.title, terms: offer.terms),
                        symbol: offer.category.symbol, videoURL: media.videoURL,
                        imageData: media.previewImageData, photoURL: photoURL,
                        likes: 0, comments: [], postedAt: .now)
        if Backend.isLive {
            publishLive(reel)
        } else {
            reels.append(reel)
        }
    }

    /// An approved change to an offer that already has a reel (BE-6): the reel gets the new photo
    /// or video and offer text, and keeps its likes and comments. A new picture is shown again even if
    /// the old one was hidden, because staff have just approved it. The caption only changes when it
    /// is still the one made from the offer (`previous`), so a caption the seller wrote is kept.
    /// Returns false when the offer has no live reel, so a new one is published instead.
    func updateReel(for offer: MerchantOffer, business: Business, previous: Offer?) -> Bool {
        guard let reel = reels.first(where: { $0.offerID == offer.id && $0.isLive }) else { return false }
        var fields: [String: Any] = ["offerChip": "\(offer.badge.capitalized) · \(business.name)"]
        if let previous, reel.caption == Self.caption(title: previous.title, terms: previous.terms) {
            fields["caption"] = Self.caption(title: offer.title, terms: offer.terms)
        }
        var hasNewMedia = false
        if let links = offer.media?.links, links.photoURL != reel.photoURL || links.videoURL != reel.videoURL {
            fields["photoURL"] = links.photoURL?.absoluteString ?? FieldValue.delete()
            fields["videoURL"] = links.videoURL?.absoluteString ?? FieldValue.delete()
            fields["isHidden"] = false
            fields["hiddenByStaff"] = FieldValue.delete()   // BE-7
            hasNewMedia = true
        }
        Backend.save("changed reel") { batch in
            batch.updateData(fields, forDocument: Self.document(reel.id))
            if hasNewMedia {
                // The seller's post (F13) is on their page again too, if it was hidden or deleted.
                batch.setData(["businessID": business.id.uuidString, "offerID": offer.id.uuidString,
                               "isHidden": false, "isDeleted": false],
                              forDocument: Backend.collection(FirestorePath.posts).document(offer.id.uuidString), merge: true)
            }
        }
        return true
    }

    private static func caption(title: String, terms: String) -> String {
        terms.isEmpty ? title : "\(title). \(terms)"
    }

    // MARK: Live data (BE-3)

    /// Set when a new reel's video or photo could not be uploaded; the admin console shows it.
    var publishProblem: String?
    /// Videos and photos that aren't on Cloudinary yet, kept between launches.
    private(set) var pendingMedia: [PendingReelMedia] = []
    private var uploadingIDs: Set<UUID> = []

    /// The signed-in user whose likes, saves and follows are shown. A like is refused until the
    /// liked list has loaded, so one customer can never be counted twice.
    @ObservationIgnored private var userID: String?
    @ObservationIgnored private var hasLoadedLikes = false
    @ObservationIgnored private var hasLoadedSaves = false
    @ObservationIgnored private var userListeners: [Task<Void, Never>] = []

    /// nil until the first answer arrives.
    @ObservationIgnored private var reelRecords: [(id: String, record: ReelRecord)]?
    @ObservationIgnored private var businesses: [UUID: Business] = [:]
    @ObservationIgnored private var liveComments: [UUID: [ReelComment]] = [:]

    private static func document(_ reelID: UUID) -> DocumentReference {
        Backend.collection(FirestorePath.reels).document(reelID.uuidString)
    }

    private static func commentDocument(_ commentID: UUID, on reelID: UUID) -> DocumentReference {
        document(reelID).collection(FirestorePath.comments).document(commentID.uuidString)
    }

    /// Follows reels and the customer's own lists until the app quits.
    private func follow() async {
        guard Backend.isLive else { return }
        pendingMedia = PendingReelMedia.loadAll()
        let uid: String
        do { uid = try await Backend.ensureSignedIn() } catch {
            Backend.log.error("Reels stay on sample data: \(error.localizedDescription, privacy: .public)")
            return
        }
        #if DEBUG
        await ReelSeeder.seedIfRequested(uid: uid)
        #endif
        followUser(uid)
        // Signing in to another account (BE-1) switches to that account's lists.
        _ = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            let uid = user?.uid
            Task { @MainActor in self?.followUser(uid) }
        }
        async let businesses: Void = followBusinesses()
        async let reels: Void = followReels()
        _ = await (businesses, reels)
    }

    private func followBusinesses() async {
        for await records in Backend.listen(to: Backend.collection(FirestorePath.businesses), { snapshot in
            snapshot.documents.compactMap { document in
                (try? document.data(as: BusinessRecord.self)).map { (id: document.documentID, record: $0) }
            }
        }) {
            let loaded = records.compactMap { $0.record.business(id: $0.id) }
            businesses = Dictionary(loaded.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            rebuildReels()
        }
    }

    private func followReels() async {
        for await records in Backend.listen(to: Backend.collection(FirestorePath.reels), { snapshot in
            snapshot.documents.compactMap { document in
                (try? document.data(as: ReelRecord.self)).map { (id: document.documentID, record: $0) }
            }
        }) {
            reelRecords = records
            rebuildReels()
        }
    }

    /// Joins the reel records to their businesses. Until Firestore has both, the sample reels
    /// stay, so a project that isn't seeded yet doesn't show an empty Reels tab.
    private func rebuildReels() {
        guard let reelRecords, !reelRecords.isEmpty, !businesses.isEmpty else { return }
        reels = reelRecords.compactMap { entry in
            guard let businessID = UUID(uuidString: entry.record.businessID),
                  let business = businesses[businessID],
                  let id = UUID(uuidString: entry.id) else { return nil }
            return entry.record.reel(id: entry.id, business: business, comments: liveComments[id] ?? [])
                .map { Self.withSampleMedia($0) }
        }
    }

    /// The sample reels were seeded (ReelSeeder) before they had videos, and the seeder never
    /// changes a reel that is already there. So a seeded reel with no media of its own gets
    /// its video and poster from SampleMedia. A seller's reel is never changed.
    private static func withSampleMedia(_ reel: Reel) -> Reel {
        guard reel.videoURL == nil, reel.photoURL == nil,
              let media = SampleMedia.reelMedia(for: reel.id) else { return reel }
        var reel = reel
        reel.videoURL = media.video
        reel.photoURL = media.poster
        return reel
    }

    /// Follows one user's liked reels, saved reels and followed businesses.
    private func followUser(_ uid: String?) {
        guard uid != userID else { return }
        userListeners.forEach { $0.cancel() }
        userListeners = []
        userID = uid
        hasLoadedLikes = false
        hasLoadedSaves = false
        guard let uid else {
            likedIDs = []
            savedIDs = []
            followedBusinessIDs = []
            return
        }
        userListeners = [
            Task { [weak self] in
                for await ids in Self.ids(in: FirestorePath.likedReels, of: uid) {
                    self?.likedIDs = ids
                    self?.hasLoadedLikes = true
                }
            },
            Task { [weak self] in
                for await ids in Self.ids(in: FirestorePath.savedReels, of: uid) {
                    self?.savedIDs = ids
                    self?.hasLoadedSaves = true
                }
            },
            Task { [weak self] in
                for await ids in Self.ids(in: FirestorePath.following, of: uid) {
                    self?.followedBusinessIDs = ids
                }
            },
        ]
    }

    private static func ids(in list: String, of uid: String) -> AsyncStream<Set<UUID>> {
        Backend.listen(to: Backend.userCollection(uid, list)) { snapshot in
            Set(snapshot.documents.compactMap { UUID(uuidString: $0.documentID) })
        }
    }

    private func setLiked(_ liked: Bool, _ reel: Reel) {
        guard let userID, hasLoadedLikes else { return }
        if liked { likedIDs.insert(reel.id) } else { likedIDs.remove(reel.id) }
        setEntry(liked, id: reel.id, in: FirestorePath.likedReels, of: userID, counter: "likes", what: "like")
    }

    private func setSaved(_ saved: Bool, _ reel: Reel) {
        guard let userID, hasLoadedSaves else { return }
        if saved { savedIDs.insert(reel.id) } else { savedIDs.remove(reel.id) }
        setEntry(saved, id: reel.id, in: FirestorePath.savedReels, of: userID, counter: "saves", what: "saved reel")
    }

    private func setFollowing(_ following: Bool, _ business: Business) {
        guard let userID else { return }
        if following { followedBusinessIDs.insert(business.id) } else { followedBusinessIDs.remove(business.id) }
        setEntry(following, id: business.id, in: FirestorePath.following, of: userID, counter: nil, what: "follow")
    }

    /// Adds or removes one entry in a user's list and, for reels, changes the reel's count with it.
    private func setEntry(_ isOn: Bool, id: UUID, in list: String, of uid: String, counter: String?, what: String) {
        Backend.save(what) { batch in
            let entry = Backend.userCollection(uid, list).document(id.uuidString)
            if isOn {
                batch.setData(["createdAt": Timestamp(date: .now)], forDocument: entry)
            } else {
                batch.deleteDocument(entry)
            }
            if let counter {
                batch.updateData([counter: FieldValue.increment(Int64(isOn ? 1 : -1))], forDocument: Self.document(id))
            }
        }
    }

    // MARK: Live comments

    /// Follows one reel's comments, newest first, while its comments sheet is open.
    func followComments(of reelID: UUID) async {
        guard reel(id: reelID)?.isLive == true else { return }
        let query = Self.document(reelID).collection(FirestorePath.comments)
            .order(by: "createdAt", descending: true)
            .limit(to: 200)
        for await comments in Backend.listen(to: query, { snapshot in
            snapshot.documents.compactMap { document in
                (try? document.data(as: ReelCommentRecord.self))?.comment(id: document.documentID)
            }
        }) {
            liveComments[reelID] = comments
            guard let index = reels.firstIndex(where: { $0.id == reelID }) else { continue }
            reels[index].comments = comments
        }
    }

    /// The comment shows at once through `followComments`. False when nobody is signed in yet,
    /// so the text stays in the field.
    private func saveComment(_ comment: ReelComment, to reelID: UUID) -> Bool {
        guard let userID else { return false }
        Backend.save("comment") { batch in
            let record = ReelCommentRecord(author: comment.author, authorUID: userID,
                                           text: comment.text, createdAt: comment.date)
            try batch.setData(from: record, forDocument: Self.commentDocument(comment.id, on: reelID))
            batch.updateData(["commentCount": FieldValue.increment(Int64(1))], forDocument: Self.document(reelID))
        }
        return true
    }

    // MARK: Publishing a live reel

    /// Adds the reel for everyone at once, with its artwork, then uploads its video or photo.
    /// The file is kept on this phone until the upload works, so nothing is lost if the
    /// upload fails or the app closes: the admin console shows it with "Try again".
    private func publishLive(_ reel: Reel) {
        var reel = reel
        let localVideo = reel.videoURL.flatMap { $0.isFileURL && $0.isPlayableMedia ? $0 : nil }
        if reel.videoURL?.isFileURL == true { reel.videoURL = nil }

        var media: PendingReelMedia?
        do {
            if let localVideo {
                media = try .saveVideo(localVideo, reelID: reel.id, businessName: reel.business.name, title: reel.caption)
            } else if reel.photoURL == nil, let photo = reel.imageData {
                media = try .savePhoto(photo, reelID: reel.id, businessName: reel.business.name, title: reel.caption)
            }
        } catch {
            Backend.log.error("Reel media not kept: \(error.localizedDescription, privacy: .public)")
            publishProblem = "\(reel.business.name)'s reel is live without its video or photo. \(error.localizedDescription)"
        }

        let record = ReelRecord(reel)
        Backend.save("new reel") { batch in
            var fields = try Firestore.Encoder().encode(record)
            // Adding 0 starts a new reel at 0 and leaves the numbers of one that already exists, in case
            // the admin approves before the reels have loaded (Hasan's review of #146).
            for count in ["likes", "saves", "commentCount"] { fields[count] = FieldValue.increment(Int64(0)) }
            batch.setData(fields, forDocument: Self.document(reel.id), merge: true)
        }
        if let media {
            pendingMedia.append(media)
            uploadMedia(media)
        }
    }

    func isUploading(_ media: PendingReelMedia) -> Bool { uploadingIDs.contains(media.id) }

    /// Uploads a reel's video or photo and adds it to the same reel. Also the admin's "Try again".
    func uploadMedia(_ media: PendingReelMedia) {
        guard Backend.isLive, uploadingIDs.insert(media.id).inserted else { return }
        Task {
            defer { uploadingIDs.remove(media.id) }
            do {
                var fields: [AnyHashable: Any] = [:]
                if media.isVideo {
                    let data = try await ReelVideo.compressed(media.fileURL, maxBytes: CloudinaryUploader.maxVideoBytes)
                    let video = try await CloudinaryUploader.uploadVideo(data, folder: "reels").secureURL
                    fields["videoURL"] = video.absoluteString
                    // Cloudinary makes a picture of the video when its link ends in .jpg.
                    fields["photoURL"] = video.deletingPathExtension().appendingPathExtension("jpg").absoluteString
                } else {
                    let data = try Data(contentsOf: media.fileURL)
                    fields["photoURL"] = try await CloudinaryUploader.uploadImage(data, folder: "reels").secureURL.absoluteString
                }
                // The file is only deleted after the server has the link.
                try await Self.document(media.id).updateData(fields)
                media.delete()
                pendingMedia.removeAll { $0.id == media.id }
            } catch {
                Backend.log.error("Reel media upload failed: \(error.localizedDescription, privacy: .public)")
                publishProblem = "\(media.businessName)'s reel is live without its \(media.isVideo ? "video" : "photo"). "
                    + "Use Try again on the Moderation screen. \(error.localizedDescription)"
            }
        }
    }

    // MARK: Sample reels (Figma: Reels)

    static let dateBitesReelID = UUID.sample(101)
    static let bakhoorReelID = UUID.sample(103)

    /// The sample reels, with their videos and poster frames from SampleMedia.
    static func sampleReels() -> [Reel] {
        sampleReelsWithoutMedia().map { withSampleMedia($0) }
    }

    private static func sampleReelsWithoutMedia() -> [Reel] {
        let now = Date.now
        return [
            Reel(id: dateBitesReelID, business: SampleData.lugaimat, offerID: SampleData.lugaimatBox.id,
                 offerChip: "1+1 · Luqaimat Lulu",
                 caption: "Fresh luqaimat, fried to order and drizzled with date syrup. Fridays from 4 PM 😋",
                 symbol: "birthday.cake", likes: 1840,
                 comments: [ReelComment(author: "Noor", text: "This looks amazing 😍", date: now.addingTimeInterval(-3600)),
                            ReelComment(author: "Hamad", text: "Ordered last Friday, totally worth it", date: now.addingTimeInterval(-7200))],
                 postedAt: now.addingTimeInterval(-3600)),
            Reel(id: .sample(102), business: SampleData.ummAli, offerID: SampleData.machboos.id,
                 offerChip: "20% off · Umm Ali's Kitchen",
                 caption: "Fresh machboos trays every day before noon. Order by 11 AM for lunch 🍗",
                 symbol: "fork.knife", likes: 2310,
                 comments: [ReelComment(author: "Fatema", text: "Best machboos in Muharraq!", date: now.addingTimeInterval(-5000))],
                 postedAt: now.addingTimeInterval(-7200)),
            Reel(id: bakhoorReelID, business: SampleData.noorBakhoor, offerID: SampleData.bakhoor.id,
                 offerChip: "15% off · Noor Bakhoor",
                 caption: "Making bakhoor by hand: oud, rose and a lot of patience.",
                 symbol: "flame", likes: 640, comments: [],
                 postedAt: now.addingTimeInterval(-86_400)),
            Reel(id: .sample(104), business: SampleData.baitAlHalwa, offerID: SampleData.halwaSample.id,
                 offerChip: "Free · Bait Al Halwa",
                 caption: "Halwa stirred for three hours, the way my mother taught me.",
                 symbol: "shippingbox", likes: 980,
                 comments: [ReelComment(author: "Ali", text: "Is the saffron one available?", date: now.addingTimeInterval(-9000))],
                 postedAt: now.addingTimeInterval(-2 * 86_400)),
            Reel(id: .sample(105), business: SampleData.saduByFatima, offerID: SampleData.saduBag.id,
                 offerChip: "30% off · Sadu by Fatima",
                 caption: "Every Sadu tote is woven on my loom at home – three days each.",
                 symbol: "bag", likes: 455, comments: [],
                 postedAt: now.addingTimeInterval(-3 * 86_400)),
            Reel(id: .sample(106), business: SampleData.saffronBreakfast, offerID: SampleData.karakBreakfast.id,
                 offerChip: "Free karak · Saffron Breakfast",
                 caption: "Balaleet, eggs and karak from 7 AM. Free karak with any tray today ☕️",
                 symbol: "cup.and.saucer", likes: 320, comments: [],
                 postedAt: now.addingTimeInterval(-4 * 86_400)),
        ]
    }
}
