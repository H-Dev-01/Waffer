//
//  ChooseAreaSheet.swift
//  Waffer
//
//  F06 – Screen 6.3 Choose Area
//  Figma: Overlay/Choose area
//  Developer: Ali Khalifa (202303526)
//
//  Fallback when location is off, or when the customer prefers to choose.
//  The chosen area is used by Home (1.1), Search (1.3) and the map (6.2).
//

import SwiftUI

struct ChooseAreaSheet: View {
    @Environment(DiscoveryStore.self) private var discovery
    @Environment(\.dismiss) private var dismiss

    /// Called after Done, e.g. to open the map from the permission screen.
    var onDone: (() -> Void)?

    @State private var search = ""
    /// The area tapped in this sheet; nil until the customer taps one, so Done alone changes nothing.
    @State private var draft: Area?

    private var areas: [Area] {
        let trimmed = search.trimmingCharacters(in: .whitespaces)
        let list = Area.all.sorted { discovery.businessCount(in: $0) > discovery.businessCount(in: $1) }
        guard !trimmed.isEmpty else { return list }
        return list.filter {
            $0.name.localizedCaseInsensitiveContains(trimmed)
                || AppText.translated($0.name).localizedCaseInsensitiveContains(trimmed)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // 1 Sheet title
            Text("Choose your area").font(.title3.weight(.bold))

            // 2 Area search
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(WafferTheme.muted)
                TextField("Search for an area", text: $search)
                    .autocorrectionDisabled()
            }
            .padding(.horizontal, 12)
            .frame(height: 46)
            .background(WafferTheme.beige, in: .rect(cornerRadius: 14))

            // 3–4 Area options with the selected one marked
            ScrollView {
                VStack(spacing: 0) {
                    if areas.isEmpty {
                        Text("No areas match “\(search)”.")
                            .font(.subheadline)
                            .foregroundStyle(WafferTheme.muted)
                            .padding(20)
                    }
                    ForEach(Array(areas.enumerated()), id: \.element.id) { index, area in
                        Button { draft = area } label: { row(area) }
                            .buttonStyle(.plain)
                        if index < areas.count - 1 { Divider() }
                    }
                }
                .background(WafferTheme.card, in: .rect(cornerRadius: WafferTheme.cornerRadius))
                .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius).stroke(WafferTheme.border))
            }

            // 5 Done
            Button("Done") {
                if let draft {
                    discovery.selectedArea = draft
                    discovery.usesChosenArea = true   // instead of their location
                }
                dismiss()
                onDone?()
            }
            .buttonStyle(.wafferPrimary)
        }
        .padding(20)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(WafferTheme.cream)
    }

    private func row(_ area: Area) -> some View {
        let isSelected = area.id == (draft ?? discovery.selectedArea).id
        let count = discovery.businessCount(in: area)
        return HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(LocalizedStringKey(area.name)).font(.body.weight(.semibold)).foregroundStyle(WafferTheme.ink)
                Text(Area.countText(count))
                    .font(.caption).foregroundStyle(WafferTheme.muted)
            }
            Spacer()
            ZStack {
                Circle().stroke(isSelected ? WafferTheme.red : WafferTheme.muted.opacity(0.5), lineWidth: 1.5)
                if isSelected { Circle().fill(WafferTheme.red).padding(5) }
            }
            .frame(width: 22, height: 22)
        }
        .padding(14)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

extension Area {
    /// "1 home business", "3 home businesses" (this sheet and the area step of the welcome flow).
    static func countText(_ count: Int) -> String {
        guard AppText.isArabic else { return "\(count) home business\(count == 1 ? "" : "es")" }
        return count == 0 ? "لا توجد مشاريع منزلية"
            : AppText.arabicCount(count, one: "مشروع منزلي واحد", two: "مشروعان منزليان",
                                  few: "مشاريع منزلية", many: "مشروعًا منزليًا")
    }
}

#Preview {
    Color.gray.sheet(isPresented: .constant(true)) {
        ChooseAreaSheet()
    }
    .environment(DiscoveryStore())
}
