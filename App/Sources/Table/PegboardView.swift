import CribbageCore
import SwiftUI

/// The pegboard with both sides' pegs. `holes` gives the two holes each side's pegs are in, by `Side.rawValue`.
struct PegboardView: View {
    let holes: [[Int]]
    @Environment(AppSettings.self) private var settings

    var body: some View {
        GeometryReader { proxy in
            let layout = PegboardLayout(size: proxy.size)
            ZStack {
                PegboardBackground(layout: layout, theme: settings.theme, swapped: settings.swapPegs)
                    .equatable()
                ForEach(Side.allCases, id: \.self) { side in
                    ForEach(0..<2, id: \.self) { peg in
                        PegView(colors: settings.pegColors(side), size: layout.pegSize)
                            .position(layout.hole(side, holes[side.rawValue][peg]))
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// A peg seen from above.
struct PegView: View {
    /// Centre to rim.
    let colors: [Color]
    let size: CGFloat

    var body: some View {
        Circle()
            .fill(RadialGradient(colors: colors, center: UnitPoint(x: 0.36, y: 0.3), startRadius: 0, endRadius: size * 0.7))
            .overlay { Circle().strokeBorder(.white.opacity(0.85), lineWidth: max(size * 0.09, 0.8)) }
            .frame(width: size, height: size)
            .shadow(color: .black.opacity(0.55), radius: 1.5, y: 1)
    }
}

/// The board itself: wood, painted tracks and holes. The pegs are drawn on top by `PegboardView`.
struct PegboardBackground: View, Equatable {
    let layout: PegboardLayout
    let theme: TableTheme
    /// True when the player has the theme's second colour, so the tracks are painted to match the pegs.
    let swapped: Bool

    /// Lets SwiftUI skip redrawing while pegs move over an unchanged board.
    nonisolated static func == (a: PegboardBackground, b: PegboardBackground) -> Bool {
        a.layout.size == b.layout.size && a.theme == b.theme && a.swapped == b.swapped
    }

    var body: some View {
        Canvas { context, size in
            let whole = CGRect(origin: .zero, size: size)
            let corner = min(min(size.width, size.height) * 0.14, 16)
            let outline = Path(roundedRect: whole, cornerRadius: corner)

            // Wood, with a few streaks of grain and a bevel.
            context.fill(outline, with: .linearGradient(Gradient(colors: theme.wood), startPoint: .zero, endPoint: CGPoint(x: size.width, y: size.height)))
            context.drawLayer { layer in
                layer.clip(to: outline)
                var seed: UInt32 = 7
                for _ in 0..<50 {
                    seed = seed &* 1_664_525 &+ 1_013_904_223
                    let y = CGFloat(seed >> 8 & 0xFFFF) / 65_535 * size.height
                    seed = seed &* 1_664_525 &+ 1_013_904_223
                    let x = CGFloat(seed >> 8 & 0xFFFF) / 65_535 * size.width
                    var streak = Path()
                    streak.move(to: CGPoint(x: x, y: y))
                    streak.addCurve(to: CGPoint(x: x + size.width * 0.35, y: y + 2), control1: CGPoint(x: x + size.width * 0.1, y: y - 2), control2: CGPoint(x: x + size.width * 0.25, y: y + 3))
                    layer.stroke(streak, with: .color(.black.opacity(0.07)), lineWidth: 0.8)
                }
            }
            context.stroke(Path(roundedRect: whole.insetBy(dx: 0.75, dy: 0.75), cornerRadius: corner), with: .color(.white.opacity(0.2)), lineWidth: 1.5)

            // The two painted tracks.
            for side in Side.allCases {
                var line = Path()
                line.addLines(layout.track(side))
                let paint = (side == GameModel.player) != swapped ? theme.pegA[1] : theme.pegB[1]
                context.stroke(line, with: .color(paint), style: StrokeStyle(lineWidth: layout.band, lineCap: .butt, lineJoin: .round))
            }

            // A line across the paint after every five holes; the skunk and double skunk lines stand out.
            for number in PegboardLayout.groupStarts {
                let line = layout.divider(before: number)
                var path = Path()
                path.move(to: line.from); path.addLine(to: line.to)
                let marked = number == Match.skunkLine || number == Match.doubleSkunkLine
                context.stroke(path, with: .color(marked ? .white : .black.opacity(0.45)), lineWidth: marked ? 2 : 1)
            }

            // Holes: the two starting holes and 120 along the track for each side, and the finish.
            var holes = Path()
            let radius = layout.holeRadius
            func add(_ center: CGPoint, scale: CGFloat = 1) {
                holes.addEllipse(in: CGRect(x: center.x - radius * scale, y: center.y - radius * scale, width: radius * 2 * scale, height: radius * 2 * scale))
            }
            for side in Side.allCases {
                for number in -1...120 { add(layout.hole(side, number)) }
            }
            add(layout.hole(.south, 121), scale: 1.5)
            context.fill(holes, with: .color(.black.opacity(0.7)))
        }
        .shadow(color: .black.opacity(0.5), radius: 10, y: 6)
    }
}
