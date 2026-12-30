//
//  SplashView.swift
//  Waffer
//
//  The animated splash. iOS shows the still launch screen (Info.plist › UILaunchScreen: the
//  LaunchLogo image on the LaunchBackground red) while the app starts, and a launch screen
//  can't move. This view takes over from it with the same logo in the same place, split into
//  layers (Assets › Splash…) that together are exactly LaunchLogo, and brings it to life:
//
//  1. The khatam star turns a quarter turn and swells. It has eight points, so it ends
//     looking as it started.
//  2. The gold ring and the W pop out and settle back with a small bounce.
//  3. "Waffer" rises a little.
//  4. The logo zooms towards the viewer while the red fades into the app.
//
//  About 1.3 s in all. With Reduce Motion on, it only fades.
//

import SwiftUI

struct SplashView: View {
    /// Called when the animation has finished, so the splash can be removed.
    var onFinished: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var turned = false     // 1: the star's quarter turn
    @State private var popped = false     // 2 and 3: ring, W and wordmark out
    @State private var isLeaving = false  // 4: zoom and fade

    /// The star's centre in the 200 × 230 pt logo, so it turns and grows around itself.
    private let starCentre = UnitPoint(x: 0.5, y: 81.0 / 230.0)

    var body: some View {
        ZStack {
            Color("LaunchBackground")
            ZStack {
                Image("SplashShadow")
                Image("SplashStar")
                    .rotationEffect(.degrees(turned ? 90 : 0), anchor: starCentre)
                    .scaleEffect(popped ? 1.1 : 1, anchor: starCentre)
                Image("SplashRing")
                    .scaleEffect(popped ? 1.22 : 1, anchor: starCentre)
                Image("SplashLetter")
                    .scaleEffect(popped ? 1.16 : 1, anchor: starCentre)
                Image("SplashWordmark")
                    .offset(y: popped ? -6 : 0)
            }
            .scaleEffect(isLeaving && !reduceMotion ? 1.6 : 1, anchor: starCentre)
        }
        .ignoresSafeArea()
        .opacity(isLeaving ? 0 : 1)
        .accessibilityHidden(true)
        .allowsHitTesting(!isLeaving)
        .task { await animate() }
    }

    private func animate() async {
        if reduceMotion {
            try? await Task.sleep(for: .seconds(0.6))
        } else {
            try? await Task.sleep(for: .seconds(0.1))
            withAnimation(.easeInOut(duration: 0.7)) { turned = true }
            withAnimation(.spring(duration: 0.35, bounce: 0.45)) { popped = true }
            try? await Task.sleep(for: .seconds(0.35))
            withAnimation(.spring(duration: 0.45, bounce: 0.35)) { popped = false }
            try? await Task.sleep(for: .seconds(0.45))
        }
        withAnimation(.easeIn(duration: 0.35)) { isLeaving = true }
        try? await Task.sleep(for: .seconds(0.35))
        onFinished()
    }
}

#Preview {
    SplashView {}
}
