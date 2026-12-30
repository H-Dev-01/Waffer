//
//  MerchantFormComponents.swift
//  Waffer
//
//  Seller-side form pieces from the Figma "Merchant components" frame, shared by
//  F05 (offer form) and F10 (campaign form): date field, segmented control,
//  number field and the icon-only seller tab bar.
//  Developer: Mohamed Aswad (202303626)
//

import SwiftUI

enum MerchantStyle {
    /// Small semibold label above a field ("Offer title"): 12 pt, grows with Large Text.
    static let label = Font.caption.weight(.semibold)
    /// Text inside a field: 16 pt, grows with Large Text.
    static let input = Font.callout
}

/// Shell of a beige input field (Figma "TextField": 52 pt high, 14 pt corners, 16 pt padding).
/// An error keeps the beige fill and turns the 1 pt border red (Figma 5.2 / 10.2).
struct MerchantFieldBox<Content: View>: View {
    var hasError = false
    @ViewBuilder var content: Content

    var body: some View {
        content
            .font(MerchantStyle.input)
            .foregroundStyle(WafferTheme.ink)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .background(WafferTheme.beige, in: .rect(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14)
                .stroke(hasError ? WafferTheme.red : WafferTheme.border, lineWidth: 1))
    }
}

/// Red validation message under a field: a 14 pt alert icon and 12 pt text (Figma "error").
struct ErrorText: View {
    let message: String
    init(_ message: String) { self.message = message }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "exclamationmark.circle")
                .accessibilityHidden(true)
            Text(AppText.translated(message))
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.caption)
        .foregroundStyle(WafferTheme.red)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Error: \(AppText.translated(message))")
    }
}

/// A date shown as text in a field ("19 Oct 2026"). Tapping it opens a calendar sheet.
struct MerchantDateField: View {
    let label: String
    @Binding var date: Date
    var hasError = false
    /// Shown under this field, as on the Figma "Ends" field.
    var error: String? = nil
    /// Earliest date the calendar offers, e.g. the start date for "Ends".
    var earliest: Date? = nil
    var onChange: () -> Void = {}

    @State private var isPicking = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(MerchantStyle.label).foregroundStyle(WafferTheme.ink)
            Button(action: openCalendar) {
                MerchantFieldBox(hasError: hasError || error != nil) {
                    Text(date.formatted(.dateTime.day().month(.abbreviated).year()))
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(label)
            .accessibilityValue(date.formatted(date: .long, time: .omitted))
            .accessibilityHint("Opens a calendar")
            if let error { ErrorText(error) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onChange(of: date) { onChange() }
        .sheet(isPresented: $isPicking) {
            NavigationStack {
                picker
                    .datePickerStyle(.graphical)
                    .tint(WafferTheme.red)
                    .padding()
                    .navigationTitle(label)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { isPicking = false }
                                .fontWeight(.semibold)
                                .foregroundStyle(WafferTheme.red)
                        }
                    }
            }
            .presentationDetents([.medium, .large])
        }
    }

    /// The calendar shows a date before `earliest` as `earliest`, but doesn't save it, and tapping
    /// that day does nothing (Ali's F05 test on #60). So it is saved when the calendar opens.
    private func openCalendar() {
        if let earliest {
            let firstDay = Calendar.current.startOfDay(for: earliest)
            if date < firstDay { date = firstDay }
        }
        isPicking = true
    }

    @ViewBuilder
    private var picker: some View {
        if let earliest {
            DatePicker(label, selection: $date, in: Calendar.current.startOfDay(for: earliest)...,
                       displayedComponents: .date)
        } else {
            DatePicker(label, selection: $date, displayedComponents: .date)
        }
    }
}

/// A whole-number field ("100"). An empty field counts as 0, which the form's validation rejects.
struct MerchantNumberField: View {
    @Binding var value: Int
    /// What VoiceOver reads ("Winners cap"); the placeholder is only the grey hint.
    var title = ""
    var placeholder = ""

    @State private var text = ""

    var body: some View {
        TextField(title.isEmpty ? placeholder : title, text: $text, prompt: Text(placeholder))
            .keyboardType(.numberPad)
            // The TextField's own title isn't read once the field has a value, so VoiceOver
            // said only "100, Text field" (bug #110). Now: "Winners cap, 100, Text field".
            .accessibilityLabel(title.isEmpty ? placeholder : title)
            .onAppear { text = value == 0 ? "" : "\(value)" }
            .onChange(of: text) { _, newText in
                let digits = String(newText.filter(\.isNumber).prefix(6))
                if digits != newText { text = digits }
                value = Int(digits) ?? 0
            }
            .onChange(of: value) { _, newValue in
                if (Int(text) ?? 0) != newValue { text = newValue == 0 ? "" : "\(newValue)" }
            }
    }
}

/// Two or more options in a beige track with a white selected segment (Figma "Game type").
struct MerchantSegmented<Option: Hashable>: View {
    let options: [Option]
    @Binding var selection: Option
    let title: (Option) -> String
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Stacked at accessibility text sizes, so "Scratch card" isn't split mid-word.
        (typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 0))) {
            ForEach(options, id: \.self) { option in
                let isSelected = option == selection
                Button { withAnimation(.snappy(duration: 0.2)) { selection = option } } label: {
                    // subheadline is 15 pt at the default size and grows with Dynamic Type (bug #109).
                    Text(title(option))
                        .font(.subheadline.weight(isSelected ? .semibold : .regular))
                        .foregroundStyle(isSelected ? WafferTheme.ink : WafferTheme.muted)
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 9).fill(WafferTheme.card)
                                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(WafferTheme.border))
                            }
                        }
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(4)
        .background(WafferTheme.beige, in: .rect(cornerRadius: 12))
    }
}

/// Icon-only seller tab bar with a red dot under the selected tab (Figma "Merchant components").
struct MerchantTabBar: View {
    @Binding var selection: MerchantTab

    private let items: [(tab: MerchantTab, symbol: String, name: String)] = [
        (.offers, "tag", "Offers"),
        (.orders, "receipt", "Orders"),
        (.posts, "play.circle", "Posts"),
        (.rewards, "gift", "Rewards"),
    ]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items, id: \.tab) { item in
                let isSelected = item.tab == selection
                Button { selection = item.tab } label: {
                    VStack(spacing: 4) {
                        Image(systemName: item.symbol)
                            .font(.system(size: 22, weight: .regular))
                            .foregroundStyle(isSelected ? WafferTheme.red : WafferTheme.muted)
                        Circle()
                            .fill(isSelected ? WafferTheme.red : .clear)
                            .frame(width: 4, height: 4)
                    }
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.name)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(.top, 4)
        .background(WafferTheme.cream.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { Rectangle().fill(WafferTheme.border).frame(height: 1) }
    }
}
