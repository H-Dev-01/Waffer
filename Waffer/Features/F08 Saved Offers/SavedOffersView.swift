//
//  SavedOffersView.swift
//  Waffer
//
//  F08 – Screens 8.1 Saved Offers and 8.2 Saved Offers – Empty
//  Figma: SavedOffers_Husain_202303186, SavedEmpty_Husain_202303186
//  Developer: Husain Jaafar (202303186)
//

import SwiftUI

struct SavedOffersView: View {
    @Environment(SavedOffersStore.self) private var store
    @Environment(AppRouter.self) private var router

    @State private var sort: SavedOfferSort = .endingSoonest
    @State private var isEditing = false
    @State private var selection: Set<UUID> = []
    @State private var showUndo = false
    /// Changes on every removal, so the undo timer starts again (F08 test on #52, point 5).
    @State private var undoTimer = 0
    @Environment(\.dynamicTypeSize) private var typeSize
    @AppStorage(ReminderSetting.savedBusinesses.rawValue) private var remindersOn = true

    var body: some View {
        // Refresh "Ends in …" and move offers to Expired as time passes.
        TimelineView(.periodic(from: .now, by: 60)) { context in
            content(now: context.date)
        }
        .wafferScreen("Saved offers", trailing: editButton)
        .overlay(alignment: .bottom) { undoToast }
        .animation(.default, value: store.items)
        .animation(.spring(duration: 0.3), value: showUndo)
        .task(id: undoTimer) {
            // Hide the undo message 6 seconds after the last removal. A new removal
            // cancels this wait and starts a new one, so the message doesn't vanish early.
            guard showUndo else { return }
            do { try await Task.sleep(for: .seconds(6)) } catch { return }
            showUndo = false
            store.clearUndo()
        }
        .onDisappear {
            // Leaving the screen ends the undo chance; don't carry it into the next visit.
            showUndo = false
            store.clearUndo()
        }
    }

    /// Removes offers and shows (or keeps showing) the undo message.
    private func remove(_ ids: Set<UUID>) {
        store.remove(ids: ids)
        showUndo = true
        undoTimer += 1
    }

    @ViewBuilder
    private func content(now: Date) -> some View {
        if store.items.isEmpty {
            emptyState
        } else {
            let active = store.activeOffers(sortedBy: sort, now: now)
            let expired = store.expiredOffers(now: now)
            let unavailable = store.unavailableOffers()
            ScrollView {
                VStack(spacing: 14) {
                    sortPicker
                    ForEach(active) { saved in
                        card(saved, now: now)
                    }
                    if !expired.isEmpty {
                        Text("Expired").sectionLabel().padding(.top, 6)
                        ForEach(expired) { saved in
                            card(saved, now: now)
                        }
                    }
                    if !unavailable.isEmpty {
                        Text("No longer available").sectionLabel().padding(.top, 6)
                        ForEach(unavailable) { saved in
                            card(saved, now: now, unavailable: true)
                        }
                    }
                    if !isEditing { remindersRow }
                }
                .padding(16)
                .padding(.bottom, isEditing ? 80 : 60)
            }
            .overlay(alignment: .bottom) {
                if isEditing { removeSelectedBar }
            }
        }
    }

    // MARK: 2 Edit

    private var editButton: AnyView? {
        guard !store.items.isEmpty else { return nil }
        return AnyView(
            Button(isEditing ? "Done" : "Edit") {
                isEditing.toggle()
                selection.removeAll()
            }
            .fontWeight(.semibold)
            .foregroundStyle(WafferTheme.red)
        )
    }

    private var removeSelectedBar: some View {
        Button(selection.isEmpty ? "Select offers to remove" : "Remove \(selection.count) from saved") {
            remove(selection)
            selection.removeAll()
            isEditing = false
        }
        .buttonStyle(.wafferPrimary)
        .disabled(selection.isEmpty)
        .padding(16)
        .background(.ultraThinMaterial)
    }

    // MARK: 3 Sort picker

    private var sortPicker: some View {
        Menu {
            Picker("Sort", selection: $sort) {
                ForEach(SavedOfferSort.allCases) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
            }
        } label: {
            HStack {
                Text("Sort: \(AppText.translated(sort.rawValue))").font(.subheadline.weight(.semibold))
                Spacer()
                Image(systemName: "chevron.down").font(.caption.weight(.semibold))
            }
            .foregroundStyle(WafferTheme.ink)
            .wafferCard(padding: 12)
        }
        .accessibilityLabel("Sort: \(AppText.translated(sort.rawValue))")
    }

    // MARK: 4–6 Saved offer cards

    private func card(_ saved: SavedOffer, now: Date, unavailable: Bool = false) -> some View {
        let offer = saved.offer
        // A hidden or removed offer looks like an expired one and can't be opened.
        let expired = unavailable || offer.isExpired(at: now)
        let endingSoon = !unavailable && offer.isEndingSoon(at: now)

        return Button {
            if isEditing {
                if selection.contains(saved.id) { selection.remove(saved.id) } else { selection.insert(saved.id) }
            } else if !expired {
                router.push(.offerDetail(offer))  // opens the business page (1.6)
            }
        } label: {
            Group {
                if typeSize.isAccessibilitySize {
                    // Largest text sizes: picture and badge on top, text full width below,
                    // so words don't break one per line (F08 test on #52, point 4).
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 12) {
                            selectionMark(saved)
                            OfferThumbnail(symbol: offer.symbol, photoID: offer.id, size: 56, dimmed: expired)
                            Spacer(minLength: 4)
                            endingSoonPill(endingSoon)
                        }
                        cardText(offer, expired: expired, unavailable: unavailable, endingSoon: endingSoon, now: now)
                    }
                } else {
                    HStack(spacing: 12) {
                        selectionMark(saved)
                        OfferThumbnail(symbol: offer.symbol, photoID: offer.id, size: 56, dimmed: expired)
                        cardText(offer, expired: expired, unavailable: unavailable, endingSoon: endingSoon, now: now)
                        Spacer(minLength: 4)
                        endingSoonPill(endingSoon)
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(expired ? WafferTheme.beige.opacity(0.6) : WafferTheme.card,
                        in: .rect(cornerRadius: WafferTheme.cornerRadius))
            .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius).stroke(WafferTheme.border))
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("Remove from saved", systemImage: "bookmark.slash", role: .destructive) {
                remove([saved.id])
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint(unavailable ? "No longer available"
                           : expired ? "Expired, can no longer be used" : "Opens the offer")
    }

    @ViewBuilder
    private func selectionMark(_ saved: SavedOffer) -> some View {
        if isEditing {
            Image(systemName: selection.contains(saved.id) ? "checkmark.circle.fill" : "circle")
                .font(.title3)
                .foregroundStyle(selection.contains(saved.id) ? WafferTheme.red : WafferTheme.muted)
        }
    }

    private func cardText(_ offer: Offer, expired: Bool, unavailable: Bool = false, endingSoon: Bool, now: Date) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(offer.title)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(expired ? WafferTheme.muted : WafferTheme.ink)
                .multilineTextAlignment(.leading)
            if expired {
                Text("\(offer.business.name) · \(unavailable ? AppText.string("No longer available") : offer.expiryText(at: now))")
                    .font(.caption).foregroundStyle(WafferTheme.muted.opacity(0.8))
            } else {
                Text(offer.business.name).font(.caption).foregroundStyle(WafferTheme.muted)
                Label(offer.expiryText(at: now), systemImage: "clock")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(endingSoon ? WafferTheme.red : WafferTheme.muted)
            }
        }
    }

    @ViewBuilder
    private func endingSoonPill(_ endingSoon: Bool) -> some View {
        if endingSoon && !isEditing {
            Pill(text: "Ending soon", foreground: WafferTheme.red, background: WafferTheme.redSoft)
        }
    }

    // MARK: 7 Expiry reminders

    private var remindersRow: some View {
        Button { router.push(.notificationSettings) } label: {
            HStack(spacing: 12) {
                Image(systemName: "bell").font(.title3).foregroundStyle(WafferTheme.red)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Expiry reminders").font(.subheadline.weight(.semibold)).foregroundStyle(WafferTheme.ink)
                    Text(remindersOn ? "1 day before a saved offer ends" : "Off")
                        .font(.caption).foregroundStyle(WafferTheme.muted)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(WafferTheme.muted)
            }
            .wafferCard()
        }
        .buttonStyle(.plain)
        .padding(.top, 6)
    }

    // MARK: 8 Undo message

    @ViewBuilder
    private var undoToast: some View {
        if showUndo {
            HStack {
                Text(store.lastRemoved.count > 1 ? "\(store.lastRemoved.count) offers removed from saved"
                                                 : "Offer removed from saved")
                    .font(.subheadline)
                Spacer()
                Button("UNDO") {
                    store.undoRemove()
                    showUndo = false
                }
                .font(.subheadline.weight(.bold))
                .foregroundStyle(WafferTheme.orange)
            }
            .foregroundStyle(WafferTheme.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(WafferTheme.night, in: .rect(cornerRadius: WafferTheme.buttonRadius))
            .padding(16)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    // MARK: 8.2 Empty state

    private var emptyState: some View {
        WafferEmptyState(symbol: "bookmark",
                         title: "No saved offers yet",
                         message: "Tap Save on any offer or reel. We'll keep them here, sorted by when they end.",
                         actionTitle: "Browse offers") { router.popToRoot() }
            .frame(maxHeight: .infinity)
    }
}

/// Save / unsave toggle for F01 (offer page) and F02 (reels) to reuse.
struct SaveOfferButton: View {
    @Environment(SavedOffersStore.self) private var store
    let offer: Offer

    var body: some View {
        let saved = store.isSaved(offer)
        Button {
            store.toggle(offer)
        } label: {
            Label(saved ? "Saved" : "Save", systemImage: saved ? "bookmark.fill" : "bookmark")
        }
        .sensoryFeedback(.selection, trigger: saved)
        .accessibilityLabel(saved ? "Remove from saved" : "Save offer")
    }
}

#Preview("Saved offers") {
    NavigationStack { SavedOffersView() }
        .environment(SavedOffersStore())
        .environment(AppRouter())
}

#Preview("Empty") {
    NavigationStack { SavedOffersView() }
        .environment(SavedOffersStore(sample: false))
        .environment(AppRouter())
}

#Preview("Saved offers, largest text") {
    NavigationStack { SavedOffersView() }
        .environment(SavedOffersStore())
        .environment(AppRouter())
        .dynamicTypeSize(.accessibility5)
}
