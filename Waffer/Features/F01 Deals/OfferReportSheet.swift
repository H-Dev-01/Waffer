//
//  OfferReportSheet.swift
//  Waffer
//
//  F01 – a customer reports an offer from the business page. The report goes to
//  the admin's reports queue (F07), next to the reports about reels.
//  Developer: Ali Khalifa (202303526) · Tester: Hasan Abbas (202305766)
//

import SwiftUI

/// "Report offer", with its own form, so it can sit under any offer.
struct ReportOfferButton: View {
    let offer: Offer

    /// The offer being reported, kept from the tap so it can't change under the form.
    @State private var reported: Offer?

    var body: some View {
        Button { reported = offer } label: {
            Label("Report offer", systemImage: "flag")
                .font(.subheadline)
                .foregroundStyle(WafferTheme.muted)
                .frame(minHeight: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Report offer: \(offer.title)")
        .sheet(item: $reported) { OfferReportSheet(offer: $0) }
    }
}

/// The same form as Report Reel (2.5 and 2.6).
private struct OfferReportSheet: View {
    @Environment(ModerationStore.self) private var moderation
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    let offer: Offer

    /// Listed one by one, so reasons meant for other kinds of report don't show up here.
    private let reasons: [ReportReason] = [.misleading, .expired, .inappropriate, .notHomeBusiness, .other]

    @State private var reason: ReportReason?
    @State private var details = ""
    @State private var showingSent = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Report this offer").font(.title3.weight(.bold))
                    Spacer()
                    Button("Close") { dismiss() }
                        .fontWeight(.semibold)
                        .foregroundStyle(WafferTheme.red)
                }
                Text("Tell us what's wrong with “\(offer.title)”. Reports are anonymous and reviewed by the Waffer team within 24 hours.")
                    .font(.subheadline)
                    .foregroundStyle(WafferTheme.muted)

                // One reason must be chosen
                VStack(spacing: 0) {
                    ForEach(reasons) { option in
                        Button { reason = option } label: {
                            HStack {
                                Text(LocalizedStringKey(option.rawValue))
                                    .font(.subheadline.weight(reason == option ? .semibold : .regular))
                                    .foregroundStyle(WafferTheme.ink)
                                Spacer()
                                ZStack {
                                    Circle().stroke(reason == option ? WafferTheme.red : WafferTheme.muted.opacity(0.5), lineWidth: 1.5)
                                    if reason == option { Circle().fill(WafferTheme.red).padding(5) }
                                }
                                .frame(width: 22, height: 22)
                            }
                            .padding(14)
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(reason == option ? .isSelected : [])
                        if option != reasons.last { Divider() }
                    }
                }
                .background(WafferTheme.card, in: .rect(cornerRadius: WafferTheme.cornerRadius))
                .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius).stroke(WafferTheme.border))

                VStack(alignment: .leading, spacing: 6) {
                    Text(reason == .other ? "Details (required for Other)" : "Details (optional)")
                        .font(.subheadline.weight(.semibold))
                    TextField("e.g. The price at pickup was higher", text: $details, axis: .vertical)
                        // At the largest text sizes the example needs more lines to show whole.
                        .lineLimit(typeSize.isAccessibilitySize ? 4...8 : 2...4)
                        .padding(12)
                        .background(WafferTheme.beige, in: .rect(cornerRadius: 12))
                        // Without a label, VoiceOver reads only the typed text.
                        .accessibilityLabel("Details")
                }

                Button("Submit report") {
                    guard let reason else { return }
                    moderation.submitReport(reason: reason, details: details, about: offer)
                    showingSent = true
                }
                .buttonStyle(.wafferPrimary)
                .disabled(!canSubmit)
            }
            .padding(20)
            .foregroundStyle(WafferTheme.ink)          // readable on the cream sheet in dark mode
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(WafferTheme.cream)
        .alert("Report sent", isPresented: $showingSent) {
            Button("OK") { dismiss() }
        } message: {
            Text("Thanks for letting us know. Our team will review this offer and hide it if it breaks Waffer's rules.")
        }
    }

    private var canSubmit: Bool {
        guard let reason else { return false }
        return reason != .other || !details.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
