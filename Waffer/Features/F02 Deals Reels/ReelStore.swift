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
//

import Foundation
import Observation

/// Plain data, saved as JSON, so it is nonisolated (the target defaults to MainActor).
nonisolated struct ReelComment: Identifiable, Hashable, Codable {
    var id = UUID()
    let author: String
    let text: String
    let date: Date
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
    var likes: Int
    var comments: [ReelComment]
    var postedAt: Date
    var isHidden = false            // hidden by an admin (F07)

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

    func likeCount(_ reel: Reel) -> Int { reel.likes + (isLiked(reel) ? 1 : 0) }

    func toggleLike(_ reel: Reel) {
        if likedIDs.contains(reel.id) { likedIDs.remove(reel.id) } else { likedIDs.insert(reel.id) }
        persist(likedIDs, forKey: Keys.liked)
    }

    /// Double-tap only ever likes.
    func like(_ reel: Reel) {
        guard !likedIDs.contains(reel.id) else { return }
        likedIDs.insert(reel.id)
        persist(likedIDs, forKey: Keys.liked)
    }

    func toggleSave(_ reel: Reel) {
        if savedIDs.contains(reel.id) { savedIDs.remove(reel.id) } else { savedIDs.insert(reel.id) }
        persist(savedIDs, forKey: Keys.saved)
    }

    func toggleFollow(_ business: Business) {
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
        reels[index].comments.insert(comment, at: 0)
        postedComments[reelID.uuidString, default: []].insert(comment, at: 0)
        if let data = try? JSONEncoder().encode(postedComments) {
            defaults.set(data, forKey: Keys.comments)
        }
        return true
    }

    // MARK: Admin (F07) and sellers (F05)

    func setHidden(_ hidden: Bool, reelID: UUID) {
        guard let index = reels.firstIndex(where: { $0.id == reelID }) else { return }
        reels[index].isHidden = hidden
    }

    /// Creates a reel from an approved offer that has a photo or video.
    /// A video's first frame is kept as its poster for the feed and the Saved reels grid.
    func publishReel(for offer: MerchantOffer, business: Business) {
        guard let media = offer.media, !reels.contains(where: { $0.offerID == offer.id }) else { return }
        reels.append(Reel(id: UUID(), business: business, offerID: offer.id,
                          offerChip: "\(offer.badge.capitalized) · \(business.name)",
                          caption: offer.terms.isEmpty ? offer.title : "\(offer.title). \(offer.terms)",
                          symbol: offer.category.symbol, videoURL: media.videoURL,
                          imageData: media.previewImageData,
                          likes: 0, comments: [], postedAt: .now))
    }

    // MARK: Sample reels (Figma: Reels)

    static let dateBitesReelID = UUID.sample(101)
    static let bakhoorReelID = UUID.sample(103)

    static func sampleReels() -> [Reel] {
        let now = Date.now
        return [
            Reel(id: dateBitesReelID, business: SampleData.lugaimat, offerID: SampleData.lugaimatBox.id,
                 offerChip: "1+1 · Luqaimat Lulu",
                 caption: "Soft date bites rolled with nuts and sesame. Fridays from 4 PM 😋",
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
