//
//  RewardsSheets.swift
//  Waffer
//
//  F04 – Screen 4.4 Voucher Code, the voucher wallet, and the Rewards quick actions
//  (membership tiers, member code, promo code)
//  Figma: Overlay/Voucher code · …, Overlay/Membership tiers, Voucher wallet
//  Developer: Abbas Naser (202300580)
//

import SwiftUI

// MARK: - 4.4 Voucher Code

struct VoucherCodeSheet: View {
    @Environment(\.dismiss) private var dismiss
    let voucher: Voucher

    var body: some View {
        // Scrolls when the sheet is shorter than its content (iPad, large text), so the
        // title and Done are never cut off.
        ScrollView {
            VStack(spacing: 14) {
                // 1 Voucher title
                VStack(spacing: 4) {
                    Text(voucher.title).font(.title3.weight(.bold)).multilineTextAlignment(.center)
                    Text("\(voucher.businessName ?? AppText.string("Any home business")). Pick it in Review order; it comes off at pickup.")
                        .font(.subheadline).foregroundStyle(WafferTheme.muted)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                // 2 QR code
                PickupQRCode(text: voucher.code)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Voucher QR code")
                    .frame(width: 150, height: 150)
                    .padding(8)
                    .background(.white, in: .rect(cornerRadius: 12))   // stays white so the QR code scans
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(WafferTheme.border))
                // 3 Code and validity
                Text(voucher.code)
                    .font(.system(.title3, design: .monospaced).weight(.bold))
                    .kerning(2)
                    .accessibilityLabel("Code \(voucher.code.map(String.init).joined(separator: " "))")
                Text(validityText).font(.caption).foregroundStyle(WafferTheme.muted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                // 4 Done
                Button("Done") { dismiss() }
                    .buttonStyle(.wafferPrimary)
                    .padding(.top, 4)
            }
            .padding(20)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents([.height(500), .large])
        .presentationDragIndicator(.visible)
        .foregroundStyle(WafferTheme.ink)   // readable in dark mode too
        .presentationBackground(WafferTheme.cream)
    }

    private var validityText: String {
        guard let expiresAt = voucher.expiresAt else { return AppText.string("In your wallet · worth \(voucher.amount.bd)") }
        // Whole calendar days, so a voucher redeemed just now shows 30, not 29.
        let calendar = Calendar.current
        let days = max(0, calendar.dateComponents([.day], from: calendar.startOfDay(for: .now),
                                                  to: calendar.startOfDay(for: expiresAt)).day ?? 0)
        let daysText = AppText.isArabic
            ? AppText.arabicCount(days, one: "يوم واحد", two: "يومين", few: "أيام", many: "يومًا")
            : "\(days) more day\(days == 1 ? "" : "s")"
        return AppText.string("Valid for \(daysText) · in your wallet · worth \(voucher.amount.bd)")
    }
}

// MARK: - Voucher wallet

struct VoucherWalletView: View {
    @Environment(OrderStore.self) private var orders
    @State private var codeVoucher: Voucher?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                let vouchers = orders.walletVouchers()
                if vouchers.isEmpty {
                    ContentUnavailableView("Your wallet is empty", systemImage: "wallet.pass",
                                           description: Text("Win vouchers in Play & Win or redeem your points."))
                        .padding(.top, 60)
                } else {
                    Text("Use a voucher in Review Order when you place a pickup order, or show its code at the door.")
                        .font(.caption).foregroundStyle(WafferTheme.muted)
                    ForEach(vouchers) { voucher in
                        WalletRow(voucher: voucher) { codeVoucher = voucher }
                    }
                }
            }
            .padding(16)
        }
        .foregroundStyle(WafferTheme.ink)   // readable in dark mode too
        .wafferScreen("Voucher wallet")
        .sheet(item: $codeVoucher) { VoucherCodeSheet(voucher: $0) }
    }
}

// MARK: - Membership tiers ("How it works")

struct MembershipTiersSheet: View {
    @Environment(RewardsStore.self) private var rewards
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // At accessibility text sizes the two cards go under each other and the sheet scrolls,
        // so no benefit or explanation is cut off.
        let cards = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Membership tiers").font(.title3.weight(.bold))
                cards {
                    tierCard(.silver)
                    tierCard(.gold)
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("\(rewards.lifetimePoints.formatted(.number.locale(Locale(identifier: "en")))) of \(MembershipTier.goldThreshold.formatted(.number.locale(Locale(identifier: "en")))) points earned for Gold")
                        .font(.caption).foregroundStyle(WafferTheme.muted)
                    CapProgressBar(progress: rewards.progressToGold)
                        // The bar is shared with F10, which reads it as a campaign cap.
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Progress to Gold")
                        .accessibilityValue("\(rewards.lifetimePoints.formatted()) of \(MembershipTier.goldThreshold.formatted()) points")
                }
                Text("Your tier is based on all the points you've earned, so spending points never lowers it. Earn points on every pickup order (10 per BD 1), daily check-ins and promo codes. Gold members earn 1.5× points.")
                    .font(.caption).foregroundStyle(WafferTheme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Got it") { dismiss() }
                    .buttonStyle(.wafferPrimary)
            }
            .padding(20)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .foregroundStyle(WafferTheme.ink)   // readable in dark mode too
        .presentationBackground(WafferTheme.cream)
    }

    private func tierCard(_ tier: MembershipTier) -> some View {
        let isCurrent = rewards.tier == tier
        let unlocked = tier == .silver || rewards.tier == .gold
        return VStack(alignment: .leading, spacing: 10) {
            Pill(text: AppText.string("\(AppText.translated(tier.rawValue)) tier"),
                 foreground: tier == .silver ? WafferTheme.red : WafferTheme.gold,
                 background: tier == .silver ? WafferTheme.redSoft : WafferTheme.goldSoft)
            ForEach(tier.benefits, id: \.self) { benefit in
                Label {
                    Text(LocalizedStringKey(benefit)).font(.caption).fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: unlocked ? "checkmark" : "lock")
                        .foregroundStyle(unlocked ? WafferTheme.green : WafferTheme.muted)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(WafferTheme.card, in: .rect(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(isCurrent ? WafferTheme.red : WafferTheme.border,
                                                           lineWidth: isCurrent ? 1.5 : 1))
        .accessibilityElement(children: .combine)
        .accessibilityValue(isCurrent ? "Your tier" : "")
    }
}

// MARK: - Member code

struct MemberCodeSheet: View {
    @Environment(RewardsStore.self) private var rewards
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 14) {
            Text("Your member code").font(.title3.weight(.bold))
            Text("Show it at any home business to collect points on purchases made outside the app.")
                .font(.subheadline).foregroundStyle(WafferTheme.muted).multilineTextAlignment(.center)
            PickupQRCode(text: "WAFFER-MEMBER-\(rewards.memberNumber)")
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Member QR code")
                .frame(width: 170, height: 170)
                .padding(8)
                .background(.white, in: .rect(cornerRadius: 12))   // stays white so the QR code scans
            Text("WFR-M-\(rewards.memberNumber)").font(.system(.title3, design: .monospaced).weight(.bold))
            Button("Done") { dismiss() }.buttonStyle(.wafferPrimary)
        }
        .padding(20)
        .presentationDetents([.medium])
        .foregroundStyle(WafferTheme.ink)   // readable in dark mode too
        .presentationBackground(WafferTheme.cream)
    }
}

// MARK: - Promo code

struct PromoCodeSheet: View {
    @Environment(RewardsStore.self) private var rewards
    @Environment(\.dismiss) private var dismiss

    @State private var code = ""
    @State private var result: RewardsStore.PromoResult?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Promo code").font(.title3.weight(.bold))
            Text("Enter a code from a Waffer campaign or a home business to get bonus points.")
                .font(.subheadline).foregroundStyle(WafferTheme.muted)
            TextField("e.g. WAFFER50", text: $code)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .padding(.horizontal, 14)
                .frame(height: 50)
                .background(WafferTheme.beige, in: .rect(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(isError ? WafferTheme.red : WafferTheme.border))
                .onChange(of: code) { result = nil }
            switch result {
            case .added(let points):
                Label("+\(points) points added to your balance.", systemImage: "checkmark.circle.fill")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(WafferTheme.green)
            case .alreadyUsed:
                ErrorText("You've already used this code.")
            case .invalid:
                ErrorText("That code isn't valid. Check it and try again.")
            case nil:
                EmptyView()
            }
            if case .added = result {
                Button("Done") { dismiss() }.buttonStyle(.wafferPrimary)
            } else {
                Button("Apply code") { result = rewards.applyPromoCode(code) }
                    .buttonStyle(.wafferPrimary)
                    .disabled(code.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(20)
        .presentationDetents([.height(340)])
        .foregroundStyle(WafferTheme.ink)   // readable in dark mode too
        .presentationBackground(WafferTheme.cream)
    }

    private var isError: Bool { result == .alreadyUsed || result == .invalid }
}

// MARK: - Invite (Figma: Overlay/Invite)

struct InviteSheet: View {
    @Environment(\.dismiss) private var dismiss
    let code: String
    @State private var copied = false

    private var message: String {
        "Join me on Waffer – homemade food and gifts from Bahraini home businesses. Use my code \(code) and we both get 100 points."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: "gift")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(WafferTheme.gold)
                    .frame(width: 48, height: 48)
                    .background(WafferTheme.goldSoft, in: .circle)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Give 100, get 100").font(.title3.weight(.bold))
                    Text("When a friend joins with your code and redeems a deal, you both get 100 points.")
                        .font(.subheadline).foregroundStyle(WafferTheme.muted)
                }
            }
            HStack {
                Text(code)
                    .font(.system(.title3, design: .monospaced).weight(.bold))
                    .kerning(2)
                    .textSelection(.enabled)
                Spacer()
                Button(copied ? "Copied" : "Copy") {
                    UIPasteboard.general.string = code
                    withAnimation { copied = true }
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(WafferTheme.red)
                .accessibilityLabel(copied ? "Code copied" : "Copy invite code")
            }
            .padding(.horizontal, 16)
            .frame(height: 54)
            .overlay(RoundedRectangle(cornerRadius: 14)
                .strokeBorder(WafferTheme.border, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
            ShareLink(item: message) {
                Text("Invite friends").frame(maxWidth: .infinity)
            }
            .buttonStyle(.wafferPrimary)
            Button("Close") { dismiss() }
                .buttonStyle(.wafferSecondary)
        }
        .padding(20)
        .presentationDetents([.height(330)])
        .presentationDragIndicator(.visible)
        .foregroundStyle(WafferTheme.ink)   // readable in dark mode too
        .presentationBackground(WafferTheme.cream)
        .sensoryFeedback(.success, trigger: copied)
    }
}
