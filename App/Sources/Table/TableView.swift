import CribbageCore
import SwiftUI

/// The card table with everything on it, and the taps that pick and play cards.
struct TableView: View {
    let model: GameModel
    /// False when the screen puts the crib and go buttons somewhere else, as it does on a half-open folding iPhone.
    var showsActions = true
    /// The band across the table that a bent hinge takes up, on a half-open folding iPhone. See `TableLayout`.
    var crease: ClosedRange<CGFloat>?
    @Environment(AppSettings.self) private var settings

    var body: some View {
        GeometryReader { proxy in
            let layout = TableLayout(size: proxy.size, cribSide: model.match.dealer, crease: crease)
            let theme = settings.theme
            ZStack {
                RoundedRectangle(cornerRadius: 18)
                    .fill(LinearGradient(colors: theme.felt, startPoint: .top, endPoint: .bottom))
                    .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(.black.opacity(0.35), lineWidth: 1) }
                    .shadow(color: .black.opacity(0.45), radius: 10, y: 6)
                    .accessibilityHidden(true)
                PegboardView(holes: model.pegHoles)
                    .frame(width: layout.board.width, height: layout.board.height)
                    .position(x: layout.board.midX, y: layout.board.midY)
                pack(layout, theme)
                cribSlot(layout, theme)
                count(layout)
                cards(layout, theme)
                if showsActions { actions(layout, theme) }
            }
        }
    }

    // MARK: Layers

    /// The rest of the pack, under the starter.
    private func pack(_ layout: TableLayout, _ theme: TableTheme) -> some View {
        ForEach(0..<3, id: \.self) { index in
            CardBack(size: layout.medium, colors: theme.cardBack)
                .shadow(color: .black.opacity(0.3), radius: 1, y: 1)
                .position(x: layout.deck.x - CGFloat(2 - index) * 1.2, y: layout.deck.y - CGFloat(2 - index) * 1.2)
        }
        .accessibilityHidden(true)
    }

    /// Where the crib goes: at the end of the dealer's row.
    @ViewBuilder
    private func cribSlot(_ layout: TableLayout, _ theme: TableTheme) -> some View {
        if model.match.phase != .cut {
            let size = layout.cardSize(.crib)
            RoundedRectangle(cornerRadius: size.width * 0.1)
                .strokeBorder(.white.opacity(0.3), style: StrokeStyle(lineWidth: 1.2, dash: [5, 4]))
                .frame(width: size.width, height: size.height)
                .position(layout.crib)
                .accessibilityHidden(true)
            Text("Crib")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.white.opacity(0.75))
                .fixedSize()
                .position(layout.cribLabelCenter)
                .accessibilityLabel(model.match.dealer == GameModel.player ? String(localized: "Your crib") : String(localized: "Computer's crib"))
        }
    }

    /// The running count of the play.
    @ViewBuilder
    private func count(_ layout: TableLayout) -> some View {
        if model.countVisible {
            HStack(spacing: 6) {
                Text("Count").font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.7))
                Text("\(model.match.count)")
                    .font(.title3.weight(.bold).monospacedDigit())
                    .contentTransition(.numericText())
                    .animation(.smooth(duration: 0.25), value: model.match.count)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 3)
            .background(.black.opacity(0.28), in: .capsule)
            .position(layout.countCenter)
            .transition(.opacity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Count \(model.match.count)")
            .accessibilityIdentifier("count")
        }
    }

    /// The buttons for laying away and for saying go, on the table where the player's fingers already are.
    @ViewBuilder
    private func actions(_ layout: TableLayout, _ theme: TableTheme) -> some View {
        // In the middle of a tall table. On a wide one, at the right-hand end of the row, where it is empty and
        // the right thumb rests.
        let wide = layout.size.width > layout.size.height * 1.2
        let width = max(layout.size.width - 28, 0)
        let alignment: Alignment = wide ? .trailing : .center
        if model.playerDiscarding {
            Button(model.match.dealer == GameModel.player ? String(localized: "To Your Crib") : String(localized: "To Computer's Crib"), systemImage: "tray.and.arrow.down", action: model.discard)
                .disabled(!model.canDiscard)
                .environment(\.isProminent, model.canDiscard)
                .buttonStyle(ControlButtonStyle(accent: theme.accent))
                .accessibilityIdentifier("discard")
                .frame(width: width, alignment: alignment)
                .position(x: layout.size.width / 2, y: layout.rowY)
                .zIndex(100)
                .transition(.scale(scale: 0.9).combined(with: .opacity))
        } else if model.mustGo {
            Button("Go", systemImage: "hand.raised", action: model.go)
                .environment(\.isProminent, true)
                .buttonStyle(ControlButtonStyle(accent: theme.accent))
                .shadow(color: .black.opacity(0.4), radius: 6, y: 3)
                .frame(width: width, alignment: alignment)
                .position(x: layout.size.width / 2, y: layout.rowY)
                .zIndex(100)
                .transition(.scale(scale: 0.9).combined(with: .opacity))
        }
    }

    private func cards(_ layout: TableLayout, _ theme: TableTheme) -> some View {
        let playable = model.playable
        return ForEach(model.cards) { shown in
            let size = layout.cardSize(shown.place)
            let mine = shown.place == .hand(GameModel.player)
            let selected = mine && model.selection.contains(shown.card)
            // Cards that would take the count past thirty-one are dimmed while the player chooses.
            let unplayable = mine && settings.showPlayable && model.playerToPlay && !playable.contains(shown.card)
            CardView(card: shown.card, faceUp: shown.faceUp, size: size, back: theme.cardBack,
                     dimmed: shown.dimmed || unplayable, ring: selected ? theme.accent : nil)
                .contentShape(.rect)
                .onTapGesture { if mine { model.tap(shown.card) } }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(shown.faceUp ? shown.card.localizedSpokenName : String(localized: "Face-down card"))
                .accessibilityValue(selected ? String(localized: "selected") : mine && playable.contains(shown.card) ? String(localized: "playable") : "")
                .accessibilityAddTraits(mine ? .isButton : [])
                .accessibilityIdentifier(mine ? "hand-\(shown.index)" : "")
                .accessibilityHidden(!shown.faceUp)
                .offset(y: selected ? -size.height * 0.14 : 0)
                .position(layout.center(shown))
                .zIndex(zIndex(shown))
                .animation(.snappy(duration: 0.2), value: selected)
        }
    }

    private func zIndex(_ shown: ShownCard) -> Double {
        switch shown.place {
        case .deck: 10 + Double(shown.index)
        case .starter: 30
        default: 40 + Double(shown.index)
        }
    }
}
