//
//  LocationPermissionView.swift
//  Waffer
//
//  F06 – Screen 6.1 Location Permission
//  Figma: LocationPermission_Ali_202303526
//  Developer: Ali Khalifa (202303526) · Tester: Hussain Mohammed (202402183)
//
//  Explains why location is needed before iOS asks, and offers a manual
//  alternative so customers who decline can still use the map.
//

import SwiftUI

struct LocationPermissionView: View {
    @Environment(LocationService.self) private var location
    @Environment(AppRouter.self) private var router
    @Environment(DiscoveryStore.self) private var discovery

    @State private var showingAreaPicker = false
    @State private var waitingForAnswer = false

    var body: some View {
        // Scrolls when the text is too tall for the screen (largest text sizes), so nothing is
        // cut off with "…". At smaller sizes it fills the screen and stays centred.
        GeometryReader { proxy in
            ScrollView {
                content.frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .wafferScreen("Nearby")
        .onChange(of: location.authorizationStatus) { _, _ in
            // Open the map as soon as the customer answers the iOS prompt.
            guard waitingForAnswer else { return }
            if location.isAuthorized {
                router.replaceTop(with: .nearbyMap)
            } else if location.isDenied {
                showingAreaPicker = true
            }
        }
        .sheet(isPresented: $showingAreaPicker) {
            ChooseAreaSheet { router.replaceTop(with: .nearbyMap) }
        }
    }

    private var content: some View {
        VStack(spacing: 20) {
            Spacer(minLength: 20)

            // 2 Location icon and title
            Image(systemName: "mappin.and.ellipse")
                .font(.system(size: 34, weight: .medium))
                .foregroundStyle(WafferTheme.red)
                .frame(width: 88, height: 88)
                .background(WafferTheme.redSoft, in: .circle)
                .accessibilityHidden(true)

            VStack(spacing: 10) {
                Text("Find home businesses near you")
                    .wafferHeadlineFont(28)
                    .multilineTextAlignment(.center)
                // 3 Explanation
                Text("Waffer uses your location only while the app is open, to show distances and the offers closest to you.")
                    .font(.subheadline)
                    .foregroundStyle(WafferTheme.muted)
                    .multilineTextAlignment(.center)
            }

            // 4 What it is used for
            VStack(alignment: .leading, spacing: 12) {
                usage("location", "Distance to each home business")
                usage("mappin.circle", "Pins on the map around you")
                usage("lock", "Never shared with sellers")
            }
            .wafferCard()

            if location.isDenied {
                Text("Location is turned off for Waffer. You can turn it on in Settings, or choose an area instead.")
                    .font(.footnote)
                    .foregroundStyle(WafferTheme.red)
                    .multilineTextAlignment(.center)
            }

            // 5 Allow location
            Button(location.isDenied ? "Open Settings" : "Allow location") {
                if location.isDenied {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                } else {
                    waitingForAnswer = true
                    discovery.usesChosenArea = false   // use their location once they allow it
                    location.requestPermission()
                    if location.isAuthorized { router.replaceTop(with: .nearbyMap) }
                }
            }
            .buttonStyle(.wafferPrimary)

            // 6 Choose an area instead
            Button("Choose an area instead") {
                location.hasSeenExplanation = true
                showingAreaPicker = true
            }
            .buttonStyle(.wafferSecondary)

            Spacer(minLength: 20)
        }
        .padding(16)
    }

    private func usage(_ symbol: String, _ text: LocalizedStringKey) -> some View {
        Label {
            Text(text).font(.subheadline).foregroundStyle(WafferTheme.ink)
        } icon: {
            Image(systemName: symbol).foregroundStyle(WafferTheme.red)
        }
    }
}

#Preview {
    NavigationStack { LocationPermissionView() }
        .environment(LocationService())
        .environment(AppRouter())
        .environment(DiscoveryStore())
}
