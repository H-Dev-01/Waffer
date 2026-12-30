//
//  SearchView.swift
//  Waffer
//
//  F01 – Screens 1.3 Search and 1.5 No Results
//  Figma: Search, SearchNoResults_Ali_202303526
//  Developer: Ali Khalifa (202303526) · Tester: Hasan Abbas (202305766)
//

import SwiftUI

struct SearchView: View {
    @Environment(DiscoveryStore.self) private var discovery
    @Environment(LocationService.self) private var location
    @Environment(AppRouter.self) private var router
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    @State private var query = ""
    @State private var filters = DealFilters()
    @State private var showingFilters = false
    @FocusState private var searchFocused: Bool
    /// The field is focused only the first time Search opens, not on coming Back from a result (#95).
    @State private var didFocusOnce = false

    private var isSearching: Bool {
        !query.trimmingCharacters(in: .whitespaces).isEmpty || !filters.isEmpty
    }

    private var results: SearchResults {
        discovery.search(query, filters: filters, from: discovery.referenceLocation(user: location.location))
    }

    var body: some View {
        VStack(spacing: 0) {
            searchHeader
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if !filters.chips.isEmpty { activeFilterChips }
                    if isSearching {
                        let found = results
                        Text(resultCountText(found.count))
                            .font(.caption)
                            .foregroundStyle(WafferTheme.muted)
                        if found.isEmpty {
                            noResults
                        } else {
                            resultSections(found)
                        }
                    } else {
                        browseByCategory
                    }
                    if !(isSearching && results.isEmpty) { recentSearches }
                }
                .padding(16)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(WafferTheme.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            guard !didFocusOnce else { return }
            didFocusOnce = true
            searchFocused = true
        }
        .sheet(isPresented: $showingFilters) {
            FiltersSheet(query: $query, filters: $filters)
        }
        .animation(.snappy, value: filters)
    }

    // MARK: 1–3 Search field, Filters and Cancel

    private var searchHeader: some View {
        // At the largest text sizes Filters and Cancel move under the field, so the field
        // keeps its width and the buttons don't break mid-word (#91).
        AdaptiveStack(spacing: 12) { isStacked in
            searchField
            if isStacked {
                HStack {
                    filtersButton
                    Spacer()
                    cancelButton
                }
            } else {
                filtersButton
                cancelButton
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(WafferTheme.muted)
            TextField("Search businesses and items", text: $query)
                .focused($searchFocused)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .onSubmit { discovery.recordSearch(query) }
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(WafferTheme.muted)
                }
                .accessibilityLabel("Clear search text")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(minHeight: 46)
        .background(searchFocused ? WafferTheme.card : WafferTheme.beige, in: .rect(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14)
            .stroke(searchFocused ? WafferTheme.red : .clear, lineWidth: 1.5))
    }

    private var filtersButton: some View {
        Button {
            searchFocused = false
            showingFilters = true
        } label: {
            Text(filters.chips.isEmpty ? "Filters" : "Filters (\(filters.chips.count))")
        }
        .fontWeight(.semibold)
        .foregroundStyle(WafferTheme.red)
    }

    private var cancelButton: some View {
        Button("Cancel") { dismiss() }
            .fontWeight(.semibold)
            .foregroundStyle(WafferTheme.red)
    }

    private func resultCountText(_ count: Int) -> String {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        if AppText.isArabic {
            let found = count == 0 ? "لا توجد نتائج"
                : AppText.arabicCount(count, one: "نتيجة واحدة", two: "نتيجتان", few: "نتائج", many: "نتيجة")
            return trimmed.isEmpty ? found : "\(found) عن «\(trimmed)»"
        }
        let noun = count == 1 ? "result" : "results"
        return trimmed.isEmpty ? "\(count) \(noun)" : "\(count) \(noun) for “\(trimmed)”"
    }

    // MARK: 1.5 element 2 – active filter chips

    private var activeFilterChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(filters.chips) { chip in
                    FilterChip(title: AppText.translated(chip.title)) { filters.remove(chip) }
                }
            }
        }
        .scrollClipDisabled()
    }

    // MARK: 1.3 elements 4–6 – results

    @ViewBuilder
    private func resultSections(_ results: SearchResults) -> some View {
        if !results.businesses.isEmpty {
            Text("Home businesses").sectionLabel()
            VStack(spacing: 0) {
                ForEach(Array(results.businesses.enumerated()), id: \.element.id) { index, result in
                    Button { open(result) } label: { businessRow(result) }
                        .buttonStyle(.plain)
                    if index < results.businesses.count - 1 { Divider().padding(.leading, 74) }
                }
            }
            .background(WafferTheme.card, in: .rect(cornerRadius: WafferTheme.cornerRadius))
            .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius).stroke(WafferTheme.border))
        }
        if !results.items.isEmpty {
            Text("Made at home").sectionLabel()
            VStack(spacing: 0) {
                ForEach(Array(results.items.enumerated()), id: \.element.id) { index, item in
                    Button {
                        discovery.recordSearch(query)
                        searchFocused = false   // or iOS brings the keyboard back with the page (#95)
                        router.push(.business(item.business))
                    } label: {
                        row(symbol: item.symbol, photoID: item.id, title: item.name,
                            subtitle: "\(item.business.name) · \(item.price.bd)")
                    }
                    .buttonStyle(.plain)
                    if index < results.items.count - 1 { Divider().padding(.leading, 74) }
                }
            }
            .background(WafferTheme.card, in: .rect(cornerRadius: WafferTheme.cornerRadius))
            .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius).stroke(WafferTheme.border))
        }
    }

    private func businessRow(_ result: BusinessResult) -> some View {
        let subtitle = [result.offer?.title, AppText.translated(result.business.area.name), DiscoveryStore.distanceText(result.distance)]
            .compactMap { $0 }
            .joined(separator: " · ")
        return row(symbol: result.business.symbol, photoID: result.business.id, title: result.business.name, subtitle: subtitle)
    }

    private func row(symbol: String, photoID: UUID, title: String, subtitle: String) -> some View {
        // Stacked, with the full subtitle, at the largest text sizes (no "…").
        AdaptiveStack(spacing: 12) { isStacked in
            ArtworkView(symbol: symbol, photoID: photoID, cornerRadius: 10).frame(width: 50, height: 50)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(WafferTheme.ink)
                Text(subtitle).font(.caption).foregroundStyle(WafferTheme.muted).lineLimit(isStacked ? nil : 1)
            }
            if !isStacked {
                Spacer()
                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(WafferTheme.muted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    private func open(_ result: BusinessResult) {
        discovery.recordSearch(query)
        searchFocused = false   // or iOS brings the keyboard back with the page (#95)
        if let offer = result.offer {
            router.push(.offerDetail(offer))
        } else {
            router.push(.business(result.business))
        }
    }

    // MARK: 1.3 element 7 – recent searches

    @ViewBuilder
    private var recentSearches: some View {
        if !discovery.recentSearches.isEmpty {
            HStack {
                Text("Recent searches").sectionLabel()
                Button("Clear") { discovery.clearRecentSearches() }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(WafferTheme.red)
            }
            FlowStack {
                ForEach(discovery.recentSearches, id: \.self) { term in
                    Button(term) {
                        query = term
                        discovery.recordSearch(term)
                        searchFocused = false
                    }
                    .font(.subheadline)
                    .foregroundStyle(WafferTheme.ink)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(WafferTheme.beige, in: .capsule)
                }
            }
        }
    }

    private var browseByCategory: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Browse by category").sectionLabel()
            FlowStack {
                ForEach(BusinessCategory.allCases) { category in
                    Button {
                        filters.categories = [category]
                        searchFocused = false
                    } label: {
                        Label(LocalizedStringKey(category.rawValue), systemImage: category.symbol)
                            .font(.subheadline)
                            .foregroundStyle(WafferTheme.ink)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(WafferTheme.card, in: .capsule)
                            .overlay(Capsule().stroke(WafferTheme.border))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: 1.5 No results

    private var noResults: some View {
        VStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .font(.title2.weight(.medium))
                .foregroundStyle(WafferTheme.muted)
                .frame(width: 72, height: 72)
                .background(WafferTheme.beige, in: .circle)
            Text("Nothing matches yet").wafferHeadlineFont(24)
            Text(noResultsMessage)
                .font(.subheadline)
                .foregroundStyle(WafferTheme.muted)
                .multilineTextAlignment(.center)
            Button(filters.isEmpty ? "Clear search" : "Clear all filters") {
                if filters.isEmpty { query = "" } else { filters.clear() }
            }
            .font(.body.weight(.semibold))
            .foregroundStyle(WafferTheme.ink)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(WafferTheme.card, in: .rect(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(WafferTheme.border))
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 50)
    }

    /// e.g. No home business has a “pistachio kunafa” offer ending today with pickup. Try removing a filter.
    private var noResultsMessage: String {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        var parts = [trimmed.isEmpty ? AppText.string("No home business has an offer")
                                     : AppText.string("No home business has a “\(trimmed)” offer")]
        if !filters.categories.isEmpty {
            let categories = BusinessCategory.allCases.filter { filters.categories.contains($0) }
                .map { AppText.translated($0.rawValue).lowercased() }
                .formatted(.list(type: .or).locale(AppText.language.locale))
            parts.append(AppText.string("in \(categories)"))
        }
        if filters.endingToday { parts.append(AppText.string("ending today")) }
        if filters.pickupOnly { parts.append(AppText.string("with pickup")) }
        return parts.joined(separator: " ") + ". "
            + (filters.isEmpty ? AppText.string("Check the spelling or try another word.")
                               : AppText.string("Try removing a filter."))
    }
}

#Preview {
    NavigationStack { SearchView() }
        .environment(DiscoveryStore())
        .environment(LocationService())
        .environment(AppRouter())
}
