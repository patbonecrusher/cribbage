import CribbageCore
import SwiftUI

/// One side's name, its score in the game and the games it has won in the match.
struct PlayerBadge: View {
    let model: GameModel
    let side: Side
    /// Stack the parts vertically, for the narrow column beside a landscape table.
    var stacked = false

    @Environment(AppSettings.self) private var settings

    private var isPlayer: Bool { side == GameModel.player }
    private var isDealer: Bool { model.match.dealer == side && model.match.phase != .cut }
    private var isActive: Bool {
        switch model.match.phase {
        case .play(let mover): mover == side
        case .discard: !model.match.hasDiscarded(side)
        default: false
        }
    }

    var body: some View {
        let pegs = model.match.pegs(side), games = model.match.score(side)
        // In the narrow column beside a landscape table the dealer's mark and the games won go on a second line,
        // under the name, so the badge stays short.
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: stacked ? 6 : 10) {
                PegView(colors: settings.pegColors(side), size: 18)
                VStack(alignment: .leading, spacing: 0) {
                    Text(isPlayer ? String(localized: "You") : String(localized: "Computer")).font(.subheadline.weight(.semibold)).lineLimit(1).fixedSize()
                    if !isPlayer { Text(model.level.localizedName).font(.caption2).foregroundStyle(.secondary).lineLimit(1).fixedSize() }
                }
                if stacked { Spacer(minLength: 0) } else { details(games) }
                Text("\(pegs)")
                    .font(.title2.weight(.bold).monospacedDigit())
                    .contentTransition(.numericText())
                    .animation(.smooth, value: pegs)
                    .frame(minWidth: 52, minHeight: 32)
                    .background(.white.opacity(0.12), in: .rect(cornerRadius: 8))
                    .accessibilityLabel("\(pegs) points")
            }
            if stacked, isDealer || model.match.length > 1 {
                HStack(spacing: 8) { details(games) }
            }
        }
        .frame(maxWidth: stacked ? .infinity : nil)
        .padding(.horizontal, stacked ? 8 : 12)
        .padding(.vertical, 7)
        .background(.white.opacity(isActive ? 0.13 : 0.05), in: .rect(cornerRadius: 14))
        .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(settings.theme.accent.opacity(isActive ? 0.9 : 0), lineWidth: 1.5) }
        .animation(.smooth(duration: 0.25), value: isActive)
        .animation(.smooth(duration: 0.25), value: isDealer)
        .accessibilityElement(children: .combine)
    }

    /// The dealer's mark and the games won in the match.
    @ViewBuilder
    private func details(_ games: Int) -> some View {
        if isDealer {
            Text("Dealer")
                .font(.caption2.weight(.bold))
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(settings.theme.accent.opacity(0.9), in: .capsule)
                .foregroundStyle(.black)
                .fixedSize()
                .transition(.scale.combined(with: .opacity))
        }
        if !stacked { Spacer(minLength: 0) }
        if model.match.length > 1 {
            Text(games == 1 ? String(localized: "1 game") : String(localized: "\(games) games"))
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .fixedSize()
        }
    }
}
