//
//  SplashView.swift
//  Waffer
//
//  The animated splash. iOS shows the still launch screen (Info.plist › UILaunchScreen: the
//  LaunchLogo image on the LaunchBackground red) while the app starts, and a launch screen
//  can't move. This view takes over from it with the same logo in the same place, split into
//  layers (Assets › Splash…) that together are exactly LaunchLogo, so the change can't be seen.
//
//  1. Intro (0–0.4 s): the tagline and "Made in Bahrain" fade in under the logo.
//  2. Turn (0.85–1.3 s): the logo eases back while the khatam star turns 45°, which for an
//     eight-point star ends where it began. The ring, the W and the text fade away.
//  3. Reveal (1.3–2.0 s): the star grows past the edges of the screen. It is cut out of the
//     red, so the app appears through the star until it fills the screen.
//
//  The red is never faded over the app (that showed as pink). One keyframe timeline, drawn by
//  SwiftUI frame by frame, so the motion stays smooth while the app is still loading. With
//  Reduce Motion on, nothing moves: the text appears and the splash fades out.
//

import SwiftUI

struct SplashView: View {
    /// Called when the splash has finished, so it can be removed.
    var onFinished: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection
    @State private var plays = false
    @State private var fadesOut = false      // Reduce Motion only

    /// Length of the whole timeline below.
    private static let duration = 2.0

    /// Where every part is at one moment of the animation.
    private nonisolated struct Pose: Sendable {
        var intro = 0.0      // tagline and footer: 0 hidden, 1 shown
        var turn = 0.0       // star rotation, degrees
        var scale = 1.0      // logo scale
        var hole = 0.0       // size of the star-shaped hole in the red; 0 = no hole
        var fill = 1.0       // opacity of the white star
        var details = 1.0    // opacity of everything but the star: shadow, ring, W, text
    }

    var body: some View {
        // Read here: the animator's closure isn't on the main actor, so it only gets plain values.
        let isLeftToRight = layoutDirection == .leftToRight
        Group {
            if reduceMotion {
                Frame(pose: Pose(intro: 1), isLeftToRight: isLeftToRight).opacity(fadesOut ? 0 : 1)
            } else {
                Color.clear
                    .keyframeAnimator(initialValue: Pose(), trigger: plays) { _, pose in
                        Frame(pose: pose, isLeftToRight: isLeftToRight)
                    } keyframes: { _ in
                        // 1 Intro.
                        KeyframeTrack(\.intro) {
                            CubicKeyframe(1, duration: 0.4, startVelocity: 0, endVelocity: 0)
                        }
                        // 2 Turn.
                        KeyframeTrack(\.turn) {
                            LinearKeyframe(0, duration: 0.85)
                            CubicKeyframe(45, duration: 0.45, startVelocity: 0, endVelocity: 0)
                        }
                        KeyframeTrack(\.details) {
                            LinearKeyframe(1, duration: 0.95)
                            CubicKeyframe(0, duration: 0.25, startVelocity: 0, endVelocity: 0)
                        }
                        // 3 Reveal: the star grows past the screen, as a window onto the app.
                        KeyframeTrack(\.scale) {
                            LinearKeyframe(1, duration: 0.9)
                            CubicKeyframe(0.86, duration: 0.4, startVelocity: 0, endVelocity: 0)
                            CubicKeyframe(24, duration: 0.7, startVelocity: 0)
                        }
                        KeyframeTrack(\.hole) {
                            LinearKeyframe(0, duration: 1.3)
                            MoveKeyframe(0.86)   // under the white star, so the jump can't be seen
                            CubicKeyframe(24, duration: 0.7, startVelocity: 0)
                        }
                        KeyframeTrack(\.fill) {
                            LinearKeyframe(1, duration: 1.35)
                            CubicKeyframe(0, duration: 0.2, startVelocity: 0, endVelocity: 0)
                        }
                    }
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
        .onAppear { plays = true }
        .task {
            if reduceMotion {
                try? await Task.sleep(for: .seconds(1.0))
                withAnimation(.easeOut(duration: 0.35)) { fadesOut = true }
                try? await Task.sleep(for: .seconds(0.35))
            } else {
                try? await Task.sleep(for: .seconds(Self.duration))
            }
            onFinished()
        }
    }

    /// The splash at one pose. A separate view that is not tied to the main actor, so the
    /// animator's closure can make it with no warning; SwiftUI still draws it on the main actor.
    private nonisolated struct Frame: View {
        let pose: Pose
        let isLeftToRight: Bool

        /// The logo's size in points, as in LaunchLogo.
        private static let logoSize = CGSize(width: 200, height: 230)

        /// The star's centre in the logo, so it turns and grows around itself.
        private static let starCentre = UnitPoint(x: 0.5, y: 81.0 / 230.0)

        /// The red and the logo fill the whole screen, like the launch screen; the footer
        /// keeps clear of the home indicator.
        @MainActor var body: some View {
            ZStack {
                Color("LaunchBackground")
                    .mask {
                        ZStack {
                            Rectangle()
                            star(scale: pose.hole).blendMode(.destinationOut)
                        }
                        .compositingGroup()
                    }
                    .ignoresSafeArea()

                logo
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .ignoresSafeArea()

                footer
                    .opacity(pose.intro * pose.details)
                    .offset(y: 6 * (1 - pose.intro))
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, 20)
            }
        }

        /// The five logo layers and the tagline under "Waffer".
        @MainActor private var logo: some View {
            ZStack {
                Image("SplashShadow").opacity(pose.details)
                star(scale: pose.scale).opacity(pose.fill)
                Group {
                    Image("SplashRing")
                    Image("SplashLetter")
                    Image("SplashWordmark")
                }
                .scaleEffect(pose.scale, anchor: Self.starCentre)
                .opacity(pose.details)
            }
            .frame(width: Self.logoSize.width, height: Self.logoSize.height)
            .overlay(alignment: .top) {
                Text("Deals from Bahrain's home businesses")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.white.opacity(0.85))
                    .multilineTextAlignment(.center)
                    .frame(width: 300)
                    .offset(y: Self.logoSize.height - 10 + 8 * (1 - pose.intro))
                    .opacity(pose.intro * pose.details)
            }
        }

        /// "MADE IN BAHRAIN" at the bottom, spaced out in English. Arabic letters join, so they
        /// are never spaced out.
        @MainActor private var footer: some View {
            Text("Made in Bahrain")
                .font(.system(size: 11, weight: .semibold))
                .textCase(.uppercase)
                .tracking(isLeftToRight ? 2.4 : 0)
                .foregroundStyle(.white.opacity(0.7))
        }

        /// The white khatam star at the given size, turned with the pose.
        @MainActor private func star(scale: Double) -> some View {
            Image("SplashStar")
                .rotationEffect(.degrees(pose.turn), anchor: Self.starCentre)
                .scaleEffect(scale, anchor: Self.starCentre)
        }
    }
}

#Preview {
    SplashView {}
}
