import CribbageCore
import SwiftUI

/// A playing card. Turning it over is animated as a flip about its long axis.
struct CardView: View, Animatable {
    let card: Card
    let size: CGSize
    /// Back colours, light to dark.
    let back: [Color]
    var dimmed = false
    var ring: Color?
    /// 0 when face up, 1 when face down, and in between while turning.
    private var turn: Double

    init(card: Card, faceUp: Bool = true, size: CGSize, back: [Color], dimmed: Bool = false, ring: Color? = nil) {
        self.card = card; self.size = size; self.back = back; self.dimmed = dimmed; self.ring = ring
        turn = faceUp ? 0 : 1
    }

    nonisolated var animatableData: Double {
        get { turn }
        set { turn = newValue }
    }

    private var corner: CGFloat { size.width * 0.1 }
    private var ink: Color { card.suit.isRed ? Color(hex: 0xC4161C) : Color(hex: 0x17171A) }

    var body: some View {
        ZStack {
            if turn < 0.5 {
                face
            } else {
                // Mirrored, so that it reads the right way round after the half turn.
                CardBack(size: size, colors: back).scaleEffect(x: -1)
            }
            if dimmed { RoundedRectangle(cornerRadius: corner).fill(.black.opacity(0.38)) }
            if let ring { RoundedRectangle(cornerRadius: corner).strokeBorder(ring, lineWidth: 2.5).shadow(color: ring, radius: 3) }
        }
        .frame(width: size.width, height: size.height)
        .rotation3DEffect(.degrees(turn * 180), axis: (x: 0, y: 1, z: 0), perspective: 0.3)
        .shadow(color: .black.opacity(0.4), radius: 2, y: 1.5)
    }

    private var face: some View {
        let w = size.width
        return ZStack {
            RoundedRectangle(cornerRadius: corner)
                .fill(LinearGradient(colors: [Color(hex: 0xFFFEFA), Color(hex: 0xEFEADC)], startPoint: .top, endPoint: .bottom))
            RoundedRectangle(cornerRadius: corner).strokeBorder(.black.opacity(0.25), lineWidth: 0.75)
            // The middle: one large pip, or the letter of a court card in a frame.
            if card.rank > 10 {
                RoundedRectangle(cornerRadius: w * 0.06)
                    .strokeBorder(ink.opacity(0.55), lineWidth: 1)
                    .background(ink.opacity(0.08), in: .rect(cornerRadius: w * 0.06))
                    .frame(width: w * 0.5, height: size.height * 0.52)
                    .offset(x: w * 0.1, y: size.height * 0.08)
                Text(card.rankName)
                    .font(.system(size: w * 0.4, weight: .bold, design: .serif))
                    .offset(x: w * 0.1, y: size.height * 0.08)
            } else {
                Image(systemName: Self.symbol(card.suit))
                    .font(.system(size: w * 0.4))
                    .offset(x: w * 0.1, y: size.height * 0.1)
            }
            // The index in the corner, narrow enough to read when cards overlap.
            VStack(spacing: -w * 0.02) {
                Text(card.rankName)
                    .font(.system(size: w * 0.3, weight: .bold, design: .rounded))
                    .tracking(-w * 0.02)
                Image(systemName: Self.symbol(card.suit)).font(.system(size: w * 0.19))
            }
            .frame(width: w * 0.36)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(.top, w * 0.03)
        }
        .foregroundStyle(ink)
    }

    static func symbol(_ suit: Suit) -> String {
        switch suit {
        case .clubs: "suit.club.fill"
        case .diamonds: "suit.diamond.fill"
        case .hearts: "suit.heart.fill"
        case .spades: "suit.spade.fill"
        }
    }
}

/// The back of a card.
struct CardBack: View {
    let size: CGSize
    let colors: [Color]

    var body: some View {
        let corner = size.width * 0.1
        ZStack {
            RoundedRectangle(cornerRadius: corner).fill(Color(hex: 0xF7F3E8))
            RoundedRectangle(cornerRadius: corner * 0.7)
                .fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                .padding(size.width * 0.06)
            // A lattice of fine lines, as on a real pack.
            Canvas { context, canvas in
                let step = max(canvas.width / 7, 3)
                var lines = Path()
                var x = -canvas.height
                while x < canvas.width {
                    lines.move(to: CGPoint(x: x, y: 0)); lines.addLine(to: CGPoint(x: x + canvas.height, y: canvas.height))
                    lines.move(to: CGPoint(x: x + canvas.height, y: 0)); lines.addLine(to: CGPoint(x: x, y: canvas.height))
                    x += step
                }
                context.stroke(lines, with: .color(.white.opacity(0.22)), lineWidth: 0.6)
            }
            .padding(size.width * 0.06)
            .clipShape(.rect(cornerRadius: corner * 0.7))
            RoundedRectangle(cornerRadius: corner).strokeBorder(.black.opacity(0.3), lineWidth: 0.75)
        }
        .frame(width: size.width, height: size.height)
    }
}
