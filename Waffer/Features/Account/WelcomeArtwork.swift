//
//  WelcomeArtwork.swift
//  Waffer
//
//  AUTH-1 – the Welcome screen's artwork, drawn from the Figma components:
//  Pattern/Naqsh light, Pattern/Serrated edge and Brand/Logo.
//  The shapes and sizes are taken from Figma's own SVG export of each component.
//

import SwiftUI

/// Figma "Pattern/Naqsh light": a repeating 56 pt tile with an eight-point khatam star
/// (a square and a diamond over each other), a small diamond in the middle, two ticks
/// and a chevron. Drawn as thin white lines at 13 % opacity on the red hero.
struct NaqshPattern: Shape {
    /// Where the pattern starts compared with the top-left of the shape (Figma: −23, −11).
    var origin = CGPoint(x: -23, y: -11)
    private let tile: CGFloat = 56

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let firstColumn = Int(((rect.minX - origin.x) / tile).rounded(.down)) - 1
        let firstRow = Int(((rect.minY - origin.y) / tile).rounded(.down)) - 1
        let columns = Int((rect.width / tile).rounded(.up)) + 2
        let rows = Int((rect.height / tile).rounded(.up)) + 2
        for column in firstColumn..<(firstColumn + columns) {
            for row in firstRow..<(firstRow + rows) {
                let x = origin.x + CGFloat(column) * tile
                let y = origin.y + CGFloat(row) * tile
                addTile(to: &path, x: x, y: y)
            }
        }
        return path
    }

    private func addTile(to path: inout Path, x: CGFloat, y: CGFloat) {
        func p(_ px: CGFloat, _ py: CGFloat) -> CGPoint { CGPoint(x: x + px, y: y + py) }
        // Ticks: M28 0V6, M0 28H6
        path.move(to: p(28, 0)); path.addLine(to: p(28, 6))
        path.move(to: p(0, 28)); path.addLine(to: p(6, 28))
        // Chevron: M48 8L56 0L64 8
        path.move(to: p(48, 8)); path.addLine(to: p(56, 0)); path.addLine(to: p(64, 8))
        // Square: M18 18H38V38H18Z
        path.addRect(CGRect(x: x + 18, y: y + 18, width: 20, height: 20))
        // Diamond: M28 13.86L42.14 28L28 42.14L13.86 28Z
        path.addLines([p(28, 13.86), p(42.14, 28), p(28, 42.14), p(13.86, 28)]); path.closeSubpath()
        // Small diamond: M28 24.8L31.2 28L28 31.2L24.8 28Z
        path.addLines([p(28, 24.8), p(31.2, 28), p(28, 31.2), p(24.8, 28)]); path.closeSubpath()
    }
}

/// Figma "Pattern/Serrated edge": the points of the Bahrain flag, 10 across the width and
/// 14 pt high. Filled with the sheet's colour so the sheet reaches up into the red.
struct SerratedEdge: Shape {
    var teeth = 10

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let step = rect.width / CGFloat(teeth * 2)
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        for index in 1...(teeth * 2) {
            let isPeak = index % 2 == 1
            path.addLine(to: CGPoint(x: rect.minX + CGFloat(index) * step, y: isPeak ? rect.minY : rect.maxY))
        }
        path.closeSubpath()
        return path
    }
}

/// Figma "Brand/Logo": the W in a gold ring on a white eight-point khatam star
/// (two 68 pt squares with 8 pt corners, one turned 45°), 96 pt.
struct WafferLogo: View {
    var body: some View {
        ZStack {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                RoundedRectangle(cornerRadius: 8).rotationEffect(.degrees(45))
            }
            .frame(width: 68, height: 68)
            .foregroundStyle(WafferTheme.white)
            // Figma: drop shadow y 10, blur 13, #45000A at 35 %.
            .shadow(color: Color(red: 0.27, green: 0, blue: 0.04).opacity(0.35), radius: 13, y: 10)

            Circle()
                .strokeBorder(WafferTheme.gold.opacity(0.55), lineWidth: 1.5)
                .frame(width: 44, height: 44)

            Text("W")
                .font(.wafferHeadline(44))
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)   // stays inside the star
                .foregroundStyle(WafferTheme.red)
                .offset(x: 0.5)
        }
        .frame(width: 96, height: 96)
        .accessibilityHidden(true)
    }
}

#Preview("Welcome artwork") {
    VStack(spacing: 0) {
        ZStack {
            WafferTheme.red
            NaqshPattern().stroke(WafferTheme.white.opacity(0.13), lineWidth: 1)
            WafferLogo()
        }
        .frame(height: 300)
        .overlay(alignment: .bottom) {
            SerratedEdge().fill(WafferTheme.cream).frame(height: 14).offset(y: 1)
        }
        WafferTheme.cream.frame(height: 100)
    }
}
