//
//  SplashView.swift
//  Waffer
//
//  The splash screen. iOS shows the static launch screen (Info.plist › UILaunchScreen: the
//  LaunchLogo image on the LaunchBackground red) while the app starts; this view takes over
//  from it with the same logo in the same place, then grows and fades it out into the app.
//  With Reduce Motion on, it only fades.
//

import SwiftUI

struct SplashView: View {
    /// Called when the animation has finished, so the splash can be removed.
    var onFinished: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isLeaving = false

    var body: some View {
        ZStack {
            Color("LaunchBackground")
            // Same image, size and centre as the launch screen, so the change can't be seen.
            Image("LaunchLogo")
                .scaleEffect(isLeaving && !reduceMotion ? 1.25 : 1)
        }
        .ignoresSafeArea()
        .opacity(isLeaving ? 0 : 1)
        .accessibilityHidden(true)
        .allowsHitTesting(!isLeaving)
        .task {
            try? await Task.sleep(for: .seconds(0.8))
            withAnimation(.easeIn(duration: 0.35)) { isLeaving = true }
            try? await Task.sleep(for: .seconds(0.35))
            onFinished()
        }
    }
}

#Preview {
    SplashView {}
}
