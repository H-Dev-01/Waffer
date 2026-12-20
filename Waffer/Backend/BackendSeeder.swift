//
//  BackendSeeder.swift
//  Waffer
//
//  Debug builds only: copies the demo catalogue (SampleData businesses, their
//  menus and offers) into Firestore, so every teammate starts from the same
//  live data. Safe to run again: documents keep fixed ids, so nothing is
//  duplicated, and offer end dates move forward to "from now".
//
//  How to run it: Xcode › Product › Scheme › Edit Scheme… › Run › Arguments ›
//  add `-seedFirestore`, run the app once, then untick the argument.
//

#if DEBUG
import Foundation
import OSLog
import FirebaseFirestore

enum BackendSeeder {

    static let launchArgument = "-seedFirestore"

    /// Seeds when the app was started with `-seedFirestore`.
    static func seedIfRequested(arguments: [String] = ProcessInfo.processInfo.arguments) {
        guard arguments.contains(launchArgument), Backend.isLive else { return }
        Task {
            do {
                try await Backend.ensureSignedIn()
                let count = try await seedSampleData()
                Backend.log.notice("Seeded Firestore with \(count) documents.")
            } catch {
                Backend.log.error("Seeding failed: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    /// Writes the businesses, their menus and the offers. Returns how many documents were written.
    @discardableResult
    static func seedSampleData() async throws -> Int {
        let batch = Backend.db.batch()
        var written = 0

        for business in SampleData.businesses {
            let reference = Backend.collection(FirestorePath.businesses).document(business.id.uuidString)
            try batch.setData(from: BusinessRecord(business), forDocument: reference)
            written += 1
        }

        for (index, item) in SampleData.items.enumerated() {
            let reference = Backend.collection(FirestorePath.businesses)
                .document(item.business.id.uuidString)
                .collection(FirestorePath.menu)
                .document(seedID(group: 3, index: index))
            try batch.setData(from: MenuItemRecord(item), forDocument: reference)
            written += 1
        }

        for (index, offer) in SampleData.offers.enumerated() {
            let reference = Backend.collection(FirestorePath.offers).document(seedID(group: 2, index: index))
            try batch.setData(from: OfferRecord(offer), forDocument: reference)
            written += 1
        }

        try await batch.commit()
        return written
    }

    /// Fixed ids for seeded documents, in the same style as `UUID.sample(_:)`.
    private static func seedID(group: Int, index: Int) -> String {
        String(format: "5A3B1E00-%04d-4000-8000-%012d", group, index + 1)
    }
}
#endif
