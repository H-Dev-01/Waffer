//
//  SavedOffersStore.swift
//  Waffer
//
//  F08 – Saved Offers and Expiry Visibility
//  Developer: Husain Jaafar (202303186) · Tester: Mohamed Aswad (202303626)
//
//  The customer's saved offers. F01 (offer page) and F02 (reels) save offers
//  through `toggle(_:)` – see SaveOfferButton.
//  When the app is live (BE-4) they are kept in users/{uid}/savedOffers, so they come
//  back after reinstalling. Expiry reminders are still scheduled on the phone.
//

import Foundation
import Observation
import OSLog
import FirebaseFirestore

/// users/{uid}/savedOffers/{offerID}: a copy of the offer and its business, so a saved
/// offer still shows (greyed when expired) even after the seller removes it.
nonisolated struct SavedOfferRecord: Codable, Sendable {
    var offer: OfferRecord
    var business: BusinessRecord
    var savedAt: Date
}

@MainActor
extension SavedOfferRecord {
    init(_ saved: SavedOffer) {
        self.init(offer: OfferRecord(saved.offer), business: BusinessRecord(saved.offer.business),
                  savedAt: saved.savedAt)
    }

    func savedOffer(id documentID: String) -> SavedOffer? {
        guard let business = business.business(id: offer.businessID),
              let offer = offer.offer(id: documentID, business: business) else { return nil }
        return SavedOffer(offer: offer, savedAt: savedAt)
    }
}

struct SavedOffer: Identifiable, Hashable {
    var id: UUID { offer.id }
    let offer: Offer
    let savedAt: Date
}

enum SavedOfferSort: String, CaseIterable, Identifiable {
    case endingSoonest = "Ending soonest"
    case recentlySaved = "Recently saved"
    var id: Self { self }
}

@Observable
final class SavedOffersStore {
    private(set) var items: [SavedOffer] = []

    /// Offers removed while the undo toast is showing, so they can be put back together
    /// (screen 8.1, element 8). Cleared when the toast goes away.
    private(set) var lastRemoved: [SavedOffer] = []

    /// Called whenever the saved list changes, so expiry reminders can be rescheduled.
    var onChange: (([SavedOffer]) -> Void)?

    /// Set by the app: the offer as it is now in F01's discovery list, or nil when it was
    /// hidden by admin or removed. Without it, the saved copy is shown as it was saved.
    @ObservationIgnored var currentOffer: ((UUID) -> Offer?)?

    init(sample: Bool = true) {
        if sample {
            let now = Date.now
            items = [
                SavedOffer(offer: SampleData.lugaimatBox, savedAt: now.addingTimeInterval(-3600)),
                SavedOffer(offer: SampleData.machboos, savedAt: now.addingTimeInterval(-86_400)),
                SavedOffer(offer: SampleData.bakhoor, savedAt: now.addingTimeInterval(-2 * 86_400)),
                SavedOffer(offer: SampleData.henna, savedAt: now.addingTimeInterval(-20 * 86_400)),
            ]
        }
    }

    // MARK: Queries

    func isSaved(_ offer: Offer) -> Bool { items.contains { $0.offer.id == offer.id } }

    /// The saved offer with its current details (price, end date), so a customer can't use
    /// an old copy; nil when it's no longer listed (Ali's note on #108).
    func current(_ saved: SavedOffer) -> SavedOffer? {
        guard let currentOffer else { return saved }
        if let offer = currentOffer(saved.offer.id) { return SavedOffer(offer: offer, savedAt: saved.savedAt) }
        // An offer that ended can drop out of the live list: it still shows under Expired.
        return saved.offer.isExpired() ? saved : nil
    }

    /// Offers that can still be used, in the chosen order (screen 8.1, elements 3–5).
    func activeOffers(sortedBy sort: SavedOfferSort, now: Date = .now) -> [SavedOffer] {
        let active = items.compactMap(current).filter { !$0.offer.isExpired(at: now) }
        switch sort {
        case .endingSoonest: return active.sorted { $0.offer.endsAt < $1.offer.endsAt }
        case .recentlySaved: return active.sorted { $0.savedAt > $1.savedAt }
        }
    }

    /// Expired offers stay visible in a separate greyed section (element 6), newest first.
    func expiredOffers(now: Date = .now) -> [SavedOffer] {
        items.compactMap(current).filter { $0.offer.isExpired(at: now) }.sorted { $0.offer.endsAt > $1.offer.endsAt }
    }

    /// Saved offers that are no longer listed (hidden by admin or removed): shown greyed
    /// as "No longer available", so the customer can remove them.
    func unavailableOffers() -> [SavedOffer] {
        items.filter { current($0) == nil }.sorted { $0.savedAt > $1.savedAt }
    }

    // MARK: Actions

    func save(_ offer: Offer) {
        guard !isSaved(offer) else { return }
        let saved = SavedOffer(offer: offer, savedAt: .now)
        items.append(saved)
        store([saved])
        onChange?(items)
        // The first save is when a reminder starts to matter, so ask for permission then
        // (only once, and only while the reminder is on). Once allowed, schedule again so
        // this offer's reminder isn't skipped (F08 test on #52, point 1).
        guard ReminderSetting.savedBusinesses.isOn else { return }
        Task {
            if await ExpiryReminderScheduler.requestPermissionIfNeeded() { onChange?(items) }
        }
    }

    func toggle(_ offer: Offer) {
        // Unsaving from an offer page or reel has no undo toast, so it isn't kept for UNDO.
        if isSaved(offer) { remove(ids: [offer.id], undoable: false) } else { save(offer) }
    }

    func remove(ids: Set<UUID>, undoable: Bool = true) {
        let removed = items.filter { ids.contains($0.id) }
        guard !removed.isEmpty else { return }
        items.removeAll { ids.contains($0.id) }
        // A second removal while the toast shows adds to it, so UNDO puts back both.
        if undoable { lastRemoved += removed }
        if Backend.isLive, let uid = Backend.currentUserID {
            for id in ids { savedOffersCollection(uid).document(id.uuidString).delete() }
        }
        onChange?(items)
    }

    /// Puts back the offers removed while the toast was showing.
    func undoRemove() {
        let restore = lastRemoved.filter { saved in !items.contains { $0.id == saved.id } }
        items.append(contentsOf: restore)
        lastRemoved = []
        store(restore)
        onChange?(items)
    }

    func clearUndo() { lastRemoved = [] }

    // MARK: Live sync (BE-4)

    /// Follows the signed-in customer's saved offers until the task ends. Started once by
    /// the app (WafferApp). Does nothing in demo mode, which keeps the sample list.
    func follow() async {
        guard Backend.isLive, let uid = try? await Backend.ensureSignedIn() else { return }
        for await records in Backend.listen(to: savedOffersCollection(uid), { snapshot in
            snapshot.documents.compactMap { document in
                (try? document.data(as: SavedOfferRecord.self)).map { (document.documentID, $0) }
            }
        }) {
            items = records.compactMap { $0.1.savedOffer(id: $0.0) }
            onChange?(items)
        }
    }

    private func store(_ saved: [SavedOffer]) {
        guard Backend.isLive, let uid = Backend.currentUserID else { return }
        for item in saved {
            do {
                try savedOffersCollection(uid).document(item.offer.id.uuidString)
                    .setData(from: SavedOfferRecord(item))
            } catch {
                Backend.log.error("Saved offer not stored: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    private func savedOffersCollection(_ uid: String) -> CollectionReference {
        Backend.userCollection(uid, FirestorePath.savedOffers)
    }
}
