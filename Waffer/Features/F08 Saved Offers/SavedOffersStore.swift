//
//  SavedOffersStore.swift
//  Waffer
//
//  F08 – Saved Offers and Expiry Visibility
//  Developer: Husain Jaafar (202303186) · Tester: Mohamed Aswad (202303626)
//
//  The customer's saved offers. F01 (offer page) and F02 (reels) save offers
//  through `toggle(_:)` – see SaveOfferButton.
//

import Foundation
import Observation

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

    /// Offers that can still be used, in the chosen order (screen 8.1, elements 3–5).
    func activeOffers(sortedBy sort: SavedOfferSort, now: Date = .now) -> [SavedOffer] {
        let active = items.filter { !$0.offer.isExpired(at: now) }
        switch sort {
        case .endingSoonest: return active.sorted { $0.offer.endsAt < $1.offer.endsAt }
        case .recentlySaved: return active.sorted { $0.savedAt > $1.savedAt }
        }
    }

    /// Expired offers stay visible in a separate greyed section (element 6), newest first.
    func expiredOffers(now: Date = .now) -> [SavedOffer] {
        items.filter { $0.offer.isExpired(at: now) }.sorted { $0.offer.endsAt > $1.offer.endsAt }
    }

    // MARK: Actions

    func save(_ offer: Offer) {
        guard !isSaved(offer) else { return }
        items.append(SavedOffer(offer: offer, savedAt: .now))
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
        onChange?(items)
    }

    /// Puts back the offers removed while the toast was showing.
    func undoRemove() {
        let restore = lastRemoved.filter { saved in !items.contains { $0.id == saved.id } }
        items.append(contentsOf: restore)
        lastRemoved = []
        onChange?(items)
    }

    func clearUndo() { lastRemoved = [] }
}
