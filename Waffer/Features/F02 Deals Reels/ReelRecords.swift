//
//  ReelRecords.swift
//  Waffer
//
//  BE-3 – how reels, their comments and reports are stored in Firestore.
//  Developer: Hasan Abbas (202305766) · Tester: Abbas Naser (202300580)
//
//  reels/{id}                      ReelRecord
//  reels/{id}/comments/{id}        ReelCommentRecord
//  users/{uid}/likedReels/{reelID}, savedReels/{reelID}, following/{businessID}
//

import Foundation
import OSLog
import FirebaseFirestore

extension FirestorePath {
    /// users/{uid}/likedReels: one document per liked reel, so a like is counted once.
    static let likedReels = "likedReels"
    /// users/{uid}/savedReels
    static let savedReels = "savedReels"
    /// users/{uid}/following: one document per followed business.
    static let following = "following"
}

// MARK: - reels/{id}

nonisolated struct ReelRecord: Codable, Sendable {
    /// businesses/{id}
    var businessID: String
    /// offers/{id}
    var offerID: String?
    var offerChip: String
    var caption: String
    var symbol: String
    /// The seller's video on Cloudinary.
    var videoURL: String?
    /// The seller's photo, or the first frame of the video.
    var photoURL: String?
    var likes: Int
    var saves: Int
    var commentCount: Int
    /// Set by an admin after a report (F07).
    var isHidden: Bool
    var createdAt: Date
}

/// The app models are main-actor types, so converting to and from them happens on the main actor.
@MainActor
extension ReelRecord {
    init(_ reel: Reel) {
        self.init(businessID: reel.business.id.uuidString, offerID: reel.offerID?.uuidString,
                  offerChip: reel.offerChip, caption: reel.caption, symbol: reel.symbol,
                  videoURL: reel.videoURL?.absoluteString, photoURL: reel.photoURL?.absoluteString,
                  likes: reel.likes, saves: 0, commentCount: reel.commentCount,
                  isHidden: reel.isHidden, createdAt: reel.postedAt)
    }

    /// The app model for this record, with its business already loaded.
    func reel(id documentID: String, business: Business, comments: [ReelComment]) -> Reel? {
        guard let id = UUID(uuidString: documentID) else { return nil }
        return Reel(id: id, business: business, offerID: offerID.flatMap(UUID.init(uuidString:)),
                    offerChip: offerChip, caption: caption, symbol: symbol,
                    videoURL: videoURL.flatMap { URL(string: $0) }, imageData: nil,
                    photoURL: photoURL.flatMap { URL(string: $0) },
                    likes: likes, comments: comments, liveCommentCount: commentCount,
                    postedAt: createdAt, isHidden: isHidden)
    }
}

// MARK: - reels/{id}/comments/{id}

nonisolated struct ReelCommentRecord: Codable, Sendable {
    var author: String
    /// users/{uid}
    var authorUID: String
    var text: String
    var createdAt: Date
    /// Set by an admin after a report (F07); missing on every other comment.
    var isHidden: Bool?

    /// nil for a hidden comment, so customers never see it.
    func comment(id documentID: String) -> ReelComment? {
        guard isHidden != true, let id = UUID(uuidString: documentID) else { return nil }
        return ReelComment(id: id, author: author, text: text, date: createdAt, authorUID: authorUID)
    }
}

// MARK: - Writing

extension Backend {
    /// Saves several changes together: all of them or none. Listeners on this phone show the
    /// change at once; if the server refuses it, Firestore undoes it and the reason is logged.
    static func save(_ what: String, _ changes: (WriteBatch) throws -> Void) {
        let batch = db.batch()
        do {
            try changes(batch)
        } catch {
            log.error("Could not save \(what, privacy: .public): \(error.localizedDescription, privacy: .public)")
            return
        }
        batch.commit { error in
            guard let error else { return }
            Backend.log.error("Could not save \(what, privacy: .public): \(error.localizedDescription, privacy: .public)")
        }
    }
}
