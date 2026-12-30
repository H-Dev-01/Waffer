//
//  FiltersSheet.swift
//  Waffer
//
//  F01 – Screen 1.4 Filters (bottom sheet over the search results)
//  Figma: Overlay/Filters_Ali_202303526
//  Developer: Ali Khalifa (202303526)
//

import SwiftUI

struct FiltersSheet: View {
    @Environment(\.dismiss) private var dismiss

    @Binding var query: String
    @Binding var filters: DealFilters

    // Edits are kept as a draft; closing without "Show results" discards them (element 1).
    @State private var draftQuery = ""
    @State private var draft = DealFilters()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // 2 Title and Reset
                HStack {
                    Text("Filters").font(.title3.weight(.bold))
                    Spacer()
                    let nothingToReset = draft == DealFilters()
                    Button("Reset") {
                        draft = DealFilters()
                    }
                    .fontWeight(.semibold)
                    // Muted when there's nothing to reset, so it doesn't look active (#94).
                    .foregroundStyle(nothingToReset ? WafferTheme.muted : WafferTheme.red)
                    .disabled(nothingToReset)
                }

                // 3 Search field
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(WafferTheme.muted)
                    TextField("Search", text: $draftQuery)
                        .autocorrectionDisabled()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(minHeight: 46)   // grows with the text at the largest sizes (#91)
                .background(WafferTheme.beige, in: .rect(cornerRadius: 14))

                // 4 Category chips (multi-select)
                Text("Category").sectionLabel()
                FlowStack {
                    ForEach(BusinessCategory.allCases) { category in
                        let selected = draft.categories.contains(category)
                        Button {
                            if selected { draft.categories.remove(category) } else { draft.categories.insert(category) }
                        } label: {
                            Text(LocalizedStringKey(category.rawValue))
                                .font(.subheadline.weight(selected ? .semibold : .regular))
                                .foregroundStyle(selected ? WafferTheme.white : WafferTheme.ink)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(selected ? WafferTheme.red : WafferTheme.beige, in: .capsule)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }

                // 5 Pickup / Ending today switches
                VStack(spacing: 0) {
                    toggleRow("Pickup available only", detail: "Hide businesses that only deliver",
                              isOn: $draft.pickupOnly)
                    Divider()
                    toggleRow("Ending today", detail: "Offers that end before midnight",
                              isOn: $draft.endingToday)
                }
                .background(WafferTheme.card, in: .rect(cornerRadius: WafferTheme.cornerRadius))
                .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius).stroke(WafferTheme.border))

                // 6 Sort control
                Text("Sort by").sectionLabel()
                Picker("Sort by", selection: $draft.sort) {
                    ForEach(DealSort.allCases) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
                }
                .pickerStyle(.segmented)

                // 7 Show results
                Button("Show results") {
                    query = draftQuery
                    filters = draft
                    dismiss()
                }
                .buttonStyle(.wafferPrimary)
                .padding(.top, 4)
            }
            .padding(20)
        }
        .onAppear {
            draftQuery = query
            draft = filters
        }
        // Opens full height so Show results is in view, as in mockup 1.4 (#94).
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(WafferTheme.cream)
    }

    private func toggleRow(_ title: LocalizedStringKey, detail: LocalizedStringKey, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(detail).font(.caption).foregroundStyle(WafferTheme.muted)
            }
        }
        .tint(WafferTheme.red)
        .padding(14)
    }
}

#Preview {
    Color.gray.sheet(isPresented: .constant(true)) {
        FiltersSheet(query: .constant("halwa"), filters: .constant(DealFilters(categories: [.sweets])))
    }
}
