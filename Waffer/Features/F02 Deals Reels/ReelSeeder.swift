//
//  ReelSeeder.swift
//  Waffer
//
//  BE-3, debug builds only: copies the sample reels and their comments into
//  Firestore. Start the app once with `-seedReels` (after `-seedFirestore`, which
//  adds the businesses). Reels that are already there are left alone, so running
//  it again never resets likes or comments.
//

#if DEBUG
import Foundation
import OSLog
import FirebaseFirestore

enum ReelSeeder {

    static let launchArgument = "-seedReels"

    static func seedIfRequested(uid: String, arguments: [String] = ProcessInfo.processInfo.arguments) async {
        guard arguments.contains(launchArgument) else { return }
        do {
            let existing = try await Backend.collection(FirestorePath.reels).getDocuments(source: .server)
            let existingIDs = Set(existing.documents.map(\.documentID))
            let missing = ReelStore.sampleReels().filter { !existingIDs.contains($0.id.uuidString) }
            guard !missing.isEmpty else {
                Backend.log.notice("Reels are already seeded.")
                return
            }
            let batch = Backend.db.batch()
            for reel in missing {
                let document = Backend.collection(FirestorePath.reels).document(reel.id.uuidString)
                try batch.setData(from: ReelRecord(reel), forDocument: document)
                for comment in reel.comments {
                    let record = ReelCommentRecord(author: comment.author, authorUID: uid,
                                                   text: comment.text, createdAt: comment.date)
                    try batch.setData(from: record, forDocument: document
                        .collection(FirestorePath.comments).document(comment.id.uuidString))
                }
            }
            try await batch.commit()
            Backend.log.notice("Seeded \(missing.count) reels.")
        } catch {
            Backend.log.error("Seeding reels failed: \(error.localizedDescription, privacy: .public)")
        }
    }
}
#endif
