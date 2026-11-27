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

struct ReelComment: Identifiable, Hashable {
    let id = UUID()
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
    var imageData: Data?            // or their photo
    var likes: Int
    var comments: [ReelComment]
    var postedAt: Date
    var isHidden = false            // hidden by an admin (F07)

    var audioLine: String { "Original audio · \(business.name)" }
    var shareText: String { "\(caption) – \(business.name) on Waffer" }
}

@Observable
final class ReelStore {
    private(set) var reels: [Reel]
    private(set) var likedIDs: Set<UUID> = []
    private(set) var savedIDs: Set<UUID>
    private(set) var followedBusinessIDs: Set<UUID>

    private let defaults: UserDefaults
    private enum Keys {
        static let followed = "reels.followedBusinesses"
        static let saved = "reels.saved"
    }

    init(reels: [Reel] = ReelStore.sampleReels(), defaults: UserDefaults = .standard) {
        self.reels = reels
        self.defaults = defaults
        followedBusinessIDs = Set((defaults.stringArray(forKey: Keys.followed) ?? []).compactMap(UUID.init(uuidString:)))
        savedIDs = Set((defaults.stringArray(forKey: Keys.saved) ?? []).compactMap(UUID.init(uuidString:)))
    }

    // MARK: Feeds (2.1, 2.2)

    /// Newest first; hidden reels are never shown.
    var forYou: [Reel] { reels.filter { !$0.isHidden }.sorted { $0.postedAt > $1.postedAt } }

    var following: [Reel] { forYou.filter { followedBusinessIDs.contains($0.business.id) } }

    var savedReels: [Reel] { forYou.filter { savedIDs.contains($0.id) } }

    func reel(id: UUID) -> Reel? { reels.first { $0.id == id } }

    /// Businesses with reels that the customer doesn't follow yet (Following empty state).
    var suggestedBusinesses: [Business] {
        var seen = Set<UUID>()
        return forYou.map(\.business).filter { seen.insert($0.id).inserted }
    }

    // MARK: Actions (2.1)

    func isLiked(_ reel: Reel) -> Bool { likedIDs.contains(reel.id) }
    func isSaved(_ reel: Reel) -> Bool { savedIDs.contains(reel.id) }
    func isFollowing(_ business: Business) -> Bool { followedBusinessIDs.contains(business.id) }

    func likeCount(_ reel: Reel) -> Int { reel.likes + (isLiked(reel) ? 1 : 0) }

    func toggleLike(_ reel: Reel) {
        if likedIDs.contains(reel.id) { likedIDs.remove(reel.id) } else { likedIDs.insert(reel.id) }
    }

    /// Double-tap only ever likes.
    func like(_ reel: Reel) { likedIDs.insert(reel.id) }

    func toggleSave(_ reel: Reel) {
        if savedIDs.contains(reel.id) { savedIDs.remove(reel.id) } else { savedIDs.insert(reel.id) }
        defaults.set(savedIDs.map(\.uuidString), forKey: Keys.saved)
    }

    func toggleFollow(_ business: Business) {
        if followedBusinessIDs.contains(business.id) {
            followedBusinessIDs.remove(business.id)
        } else {
            followedBusinessIDs.insert(business.id)
        }
        defaults.set(followedBusinessIDs.map(\.uuidString), forKey: Keys.followed)
    }

    /// Posts a comment (2.3). Returns false for empty text.
    @discardableResult
    func addComment(_ text: String, to reelID: UUID, author: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let index = reels.firstIndex(where: { $0.id == reelID }) else { return false }
        reels[index].comments.insert(ReelComment(author: author, text: String(trimmed.prefix(300)), date: .now), at: 0)
        return true
    }

    // MARK: Admin (F07) and sellers (F05)

    func setHidden(_ hidden: Bool, reelID: UUID) {
        guard let index = reels.firstIndex(where: { $0.id == reelID }) else { return }
        reels[index].isHidden = hidden
    }

    /// Creates a reel from an approved offer that has a photo or video.
    func publishReel(for offer: MerchantOffer, business: Business) {
        guard let media = offer.media, !reels.contains(where: { $0.offerID == offer.id }) else { return }
        reels.append(Reel(id: UUID(), business: business, offerID: offer.id,
                          offerChip: "\(offer.badge.capitalized) · \(business.name)",
                          caption: offer.terms.isEmpty ? offer.title : "\(offer.title). \(offer.terms)",
                          symbol: offer.category.symbol, videoURL: media.videoURL,
                          imageData: media.kind == .photo ? media.previewImageData : nil,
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
