//
//  MerchantPost.swift
//  Waffer
//
//  F13 – Merchant Posts and Insights
//  Developer: Mohamed Aswad (202303626) · Tester: Ali Khalifa (202303526)
//
//  A reel or photo on the seller's page, with the numbers shown in My posts
//  and on its insights screen.
//

import Foundation

enum MerchantPostKind: String, CaseIterable, Identifiable, Hashable {
    case reel, photo

    var id: Self { self }
    var name: String { self == .reel ? "Reel" : "Photo" }          // "Reel insights", "Reel deleted"
    var tabTitle: String { self == .reel ? "Reels" : "Photos" }    // "Reels (6)"
}

enum MerchantPostStatus: Hashable {
    case live
    case inReview          // waiting for an admin (F07)
    case hidden            // hidden by the seller
    case hiddenByAdmin     // hidden after reports (F07); the seller can't show it again

    /// Label on the tile. Live posts have none.
    var tileLabel: String? {
        switch self {
        case .live: nil
        case .inReview: "In review"
        case .hidden, .hiddenByAdmin: "Hidden"
        }
    }

    /// Label on the insights screen.
    var insightsLabel: String {
        switch self {
        case .live: "Live on your page"
        case .inReview: "In review"
        case .hidden: "Hidden from feed"
        case .hiddenByAdmin: "Hidden by Waffer"
        }
    }
}

struct MerchantPost: Identifiable, Hashable {
    let id: UUID
    var kind: MerchantPostKind
    var caption: String
    var postedAt: Date
    var isInReview = false
    var isHiddenBySeller = false
    /// Live posts (BE-6): the customers' reel was hidden after reports (F07).
    var isHiddenByAdmin = false

    // Picture: a sample photo from the asset catalogue, or the seller's own upload (F05).
    var imageName: String?
    var imageData: Data?
    var photoURL: URL?                 // the same picture on Cloudinary (BE-6)
    var symbol = "fork.knife"          // artwork when there is no picture
    var videoURL: URL?
    var duration: TimeInterval?

    // Links to other features
    var offerID: UUID?                 // the linked offer (F05)
    var reelID: UUID?                  // the customer reel (F02)
    /// True when the post was made from an offer the seller submitted with its own photo or video.
    var isFromOffer = false
    /// True when the offer's customer reel still shows a picture the seller deleted before sending
    /// a new one. That reel stays hidden, so this post doesn't use it.
    var hasOldReel = false

    // Numbers
    var views = 0
    var likes = 0
    var saves = 0
    var shares = 0
    var viewsTrendPercent: Int?        // "+18% this week"
    var newSavesThisWeek = 0
    var topShareChannel: String?       // "Mostly WhatsApp"
    var offerOpens = 0
    var comments: [ReelComment] = []
    /// Set for posts from Firestore (BE-6), whose comments load when the insights open.
    var liveCommentCount: Int?
    /// Comments after this moment count as new.
    var commentsReadAt: Date = .distantPast

    /// True for posts from Firestore: likes, saves and comments are real, and views and shares
    /// aren't counted there, so the screens leave them out.
    var isLive: Bool { liveCommentCount != nil }

    /// "0:42"
    var durationText: String? {
        guard let duration else { return nil }
        let seconds = Int(duration.rounded())
        return "\(seconds / 60):\(String(format: "%02d", seconds % 60))"
    }

    static let captionLimit = 150

    /// What is wrong with a caption, or nil when it can be saved.
    static func captionError(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return "Add a caption customers will see." }
        if trimmed.count > captionLimit { return "Use \(captionLimit) characters or fewer." }
        return nil
    }
}

/// Totals for the seller's page over the last 30 days.
struct MerchantPageStats: Hashable {
    var views = 0
    var followers = 0
    var saves = 0
}

extension Int {
    /// Short count for tiles and totals: 960, "2.4k", "12.4k", "1.2m". Rounds down, so it never shows more than there is.
    var shortCount: String {
        func short(_ unit: Int, _ suffix: String) -> String {
            let tenths = self / (unit / 10)
            return tenths % 10 == 0 ? "\(tenths / 10)\(suffix)" : "\(tenths / 10).\(tenths % 10)\(suffix)"
        }
        if self >= 1_000_000 { return short(1_000_000, "m") }
        if self >= 1_000 { return short(1_000, "k") }
        return "\(self)"
    }
}
