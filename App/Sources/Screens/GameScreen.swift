import CribbageCore
import SwiftUI

/// The match in play: the pegboard, the card table, both scores and the controls. Lays itself out for portrait or
/// landscape.
struct GameScreen: View {
    let model: GameModel
    let leave: () -> Void
    let rematch: () -> Void

    @Environment(AppSettings.self) private var settings
    @Environment(\.scenePhase) private var scenePhase
    @State private var confirmingResign = false
    @State private var showingSettings = false
    @State private var help: Help?
    /// A first match, with the deal held back until the how-to-play page has been put away.
    @State private var introducing = false

    /// Why the how-to-play page is up.
    private enum Help: String, Identifiable {
        /// Unasked, before a first match.
        case introduction
        case asked
        var id: String { rawValue }
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                if let halves = proxy.foldHalves() {
                    foldedLayout(tableArea: halves.main, panelArea: halves.side)
                } else {
                    // Beside the table when the screen is clearly wider than tall; otherwise above and below it.
                    if proxy.size.width > proxy.size.height * 1.2 && proxy.size.width >= 600 {
                        besideLayout(proxy.size, leadingInset: proxy.safeAreaInsets.leading)
                    } else {
                        stackedLayout(proxy.size)
                    }
                    overlays
                }
            }
        }
        .scaledForBigScreens()
        .preferredColorScheme(.dark)
        .tint(settings.theme.accent)
        .sensoryFeedback(.impact(weight: .light), trigger: model.cardCount) { _, _ in settings.hapticsOn }
        .sensoryFeedback(.impact(flexibility: .rigid, intensity: 1), trigger: model.pegCount) { _, _ in settings.hapticsOn }
        .sensoryFeedback(trigger: model.showingResult) { _, shown in
            guard shown, settings.hapticsOn else { return nil }
            return model.match.lastResult?.winner == GameModel.player ? .success : .error
        }
        .onChange(of: scenePhase) { _, phase in if phase != .active { model.stop() } else if !introducing { model.resume() } }
        .onAppear {
            // Before a first match, offer the rules and hold the deal until they are put away. Not in a demo.
            let demo = UserDefaults.standard.string(forKey: "demo") != nil || UserDefaults.standard.bool(forKey: "demoAutoplay")
            if !settings.seenHowToPlay && !demo {
                settings.seenHowToPlay = true
                introducing = true
                // The new-match sheet is still on its way out, and a sheet cannot go up until it has gone.
                Task {
                    try? await Task.sleep(for: .seconds(0.7))
                    help = .introduction
                }
            } else {
                model.resume()
            }
        }
        .onDisappear { model.stop() }
        .sheet(isPresented: $showingSettings) { SettingsScreen() }
        .sheet(item: $help, onDismiss: { introducing = false; model.resume() }) { RulesScreen(firstTime: $0 == .introduction) }
    }

    private var resignTitle: String {
        let cost = model.resignationCost
        return cost == 1 ? String(localized: "Resign this game?") : String(localized: "Resign this game? Short of the skunk line, it counts as \(cost) games.")
    }

    // MARK: Layouts

    /// The card table, with the pegboard lying on it between the two sides.
    private var playArea: some View { TableView(model: model) }

    private func stackedLayout(_ size: CGSize) -> some View {
        VStack(spacing: 8) {
            HStack(alignment: .center) {
                menu
                Spacer()
                // What to do next goes under the title, so nothing but the score sits below the table.
                VStack(spacing: 1) {
                    matchLabel
                    controls.font(.caption).lineLimit(1)
                }
                Spacer()
                hintButton
            }
            PlayerBadge(model: model, side: GameModel.computer)
            playArea
            PlayerBadge(model: model, side: GameModel.player)
        }
        .frame(maxWidth: 700)
        .padding(.horizontal, 8)
        // The outside of a folded iPhone has no status bar above the app, so the title needs a margin of its own.
        .padding(.top, 6)
        .padding(.bottom, 2)
    }

    private func besideLayout(_ size: CGSize, leadingInset: CGFloat) -> some View {
        // On an iPhone the band beside the sensor housing is kept clear, which leaves a wide empty margin. The scores
        // sit above and below the housing, so the column moves out into the band and the table gets the room. The
        // margin that is left keeps the badges inside the screen's rounded corners.
        let reclaimed = leadingInset > 30
        return HStack(spacing: 12) {
            VStack(spacing: 10) {
                PlayerBadge(model: model, side: GameModel.computer, stacked: true)
                Spacer(minLength: 0)
                // The middle of the column is level with the housing, so the writing there stays out from under it.
                Group {
                    matchLabel.font(.caption).foregroundStyle(.secondary)
                    controls.font(.footnote).lineLimit(2).multilineTextAlignment(.center)
                }
                .padding(.leading, reclaimed ? max(leadingInset - 24, 0) : 0)
                Spacer(minLength: 0)
                PlayerBadge(model: model, side: GameModel.player, stacked: true)
            }
            .frame(width: 180)
            playArea
            // The menu and the hint go in the strip beside the table that the screen's rounded corners and
            // sensors keep clear, which would otherwise be empty.
            VStack(spacing: 8) {
                menu
                hintButton
                Spacer(minLength: 0)
            }
            .frame(width: 44)
        }
        .padding(.horizontal, 8)
        .padding(.leading, reclaimed ? 16 : 0)
        // The same margin above and below: the table runs down past the home indicator's strip, which would
        // otherwise leave a wider gap at the bottom than at the top.
        .padding(.vertical, 10)
        .ignoresSafeArea(.container, edges: reclaimed ? [.bottom, .trailing, .leading] : [.bottom, .trailing])
    }

    /// Half open on a folding iPhone: the board and the table on one half, everything else on the other.
    ///
    /// When the crease runs across, the felt carries on over it and the player's hand lies just below, on the flat
    /// half where the fingers are. That leaves the standing half to the pegboard and the cards in play.
    private func foldedLayout(tableArea: CGRect, panelArea: CGRect) -> some View {
        let across = panelArea.minY >= tableArea.maxY
        // How far the table reaches into the flat half.
        let reach: CGFloat = across ? min(170, panelArea.height * 0.36) : 0
        let tableHeight = across ? panelArea.minY - tableArea.minY + reach : tableArea.height
        // In the table's own coordinates, inside its margin of 8.
        let crease: ClosedRange<CGFloat>? = across ? (tableArea.height - 8)...(panelArea.minY - tableArea.minY - 8) : nil
        return ZStack(alignment: .topLeading) {
            // The buttons go on the other half, which lies flat under the hand; the table half stands up like a screen.
            TableView(model: model, showsActions: false, crease: crease)
                .padding(8)
                .frame(width: tableArea.width, height: tableHeight)
                .offset(x: tableArea.minX, y: tableArea.minY)
            VStack(spacing: 10) {
                HStack(alignment: .center) {
                    menu
                    Spacer()
                    matchLabel
                    Spacer()
                    hintButton
                }
                PlayerBadge(model: model, side: GameModel.computer)
                PlayerBadge(model: model, side: GameModel.player)
                controls.frame(height: 24)
                foldActions
                Spacer(minLength: 0)
            }
            .frame(maxWidth: 460)
            .padding(.horizontal, 8)
            .padding(.vertical, across ? 2 : 8)
            .frame(width: panelArea.width, height: panelArea.height - reach)
            .offset(x: panelArea.minX, y: panelArea.minY + reach)
            // Messages and the counting cards may cover the hand: they have the whole half.
            ZStack { overlays }
                .frame(width: panelArea.width, height: panelArea.height)
                .offset(x: panelArea.minX, y: panelArea.minY)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: Pieces

    /// The crib and go buttons for the half-open layout, full width so they are easy to hit without looking.
    @ViewBuilder
    private var foldActions: some View {
        Group {
            if model.playerDiscarding {
                Button(model.match.dealer == GameModel.player ? String(localized: "To Your Crib") : String(localized: "To Computer's Crib"), systemImage: "tray.and.arrow.down", action: model.discard)
                    .disabled(!model.canDiscard)
                    .environment(\.isProminent, model.canDiscard)
                    .accessibilityIdentifier("discard")
            } else if model.mustGo {
                Button("Go", systemImage: "hand.raised", action: model.go).environment(\.isProminent, true)
            }
        }
        .buttonStyle(ControlButtonStyle(accent: settings.theme.accent, wide: true))
        .frame(maxWidth: 340)
        .transition(.scale(scale: 0.9).combined(with: .opacity))
    }

    private var matchLabel: some View {
        Text(model.match.length == 1 ? String(localized: "Single game") : String(localized: "Match to \(model.match.length)"))
            .font(.subheadline.weight(.semibold))
            .lineLimit(1)
    }

    private var menu: some View {
        Menu {
            Button("Resign Game", systemImage: "flag") { confirmingResign = true }.disabled(!model.canResign)
            Button("How to Play", systemImage: "book") { help = .asked }
            Button("Settings", systemImage: "gearshape") { showingSettings = true }
            Divider()
            Button("Main Menu", systemImage: "house", action: leave)
        } label: {
            Image(systemName: "line.3.horizontal.circle.fill")
                .font(.title)
                .symbolRenderingMode(.hierarchical)
                .frame(minWidth: 44, minHeight: 44)
        }
        .accessibilityLabel("Menu")
        // On the menu button, so that on an iPad the question appears beside it rather than mid-screen.
        .confirmationDialog(resignTitle, isPresented: $confirmingResign, titleVisibility: .visible) {
            Button("Resign", role: .destructive, action: model.resign)
        }
    }

    private var hintButton: some View {
        Button(action: model.showHint) {
            Image(systemName: "lightbulb.circle.fill")
                .font(.title)
                .symbolRenderingMode(.hierarchical)
                .frame(minWidth: 44, minHeight: 44)
        }
        .disabled(!model.canHint)
        .opacity(model.canHint ? 1 : 0.35)
        .accessibilityLabel("Hint")
    }

    /// A line saying what the player can do right now. The buttons themselves are on the table.
    private var controls: some View {
        HStack(spacing: 10) { controlButtons }
            .font(.subheadline)
            .foregroundStyle(.secondary)
            // Some languages need more room for the same thing.
            .minimumScaleFactor(0.75)
            .buttonStyle(ControlButtonStyle(accent: settings.theme.accent))
            .animation(.smooth(duration: 0.2), value: model.playerToPlay)
            .animation(.smooth(duration: 0.2), value: model.playerDiscarding)
    }

    @ViewBuilder
    private var controlButtons: some View {
        if model.showing != nil || model.showingResult || model.claiming != nil {
            EmptyView()
        } else if model.playerDiscarding {
            Label(model.match.dealer == GameModel.player ? String(localized: "Pick two cards for your crib") : String(localized: "Pick two cards for the computer's crib"), systemImage: "hand.tap")
                
        } else if model.mustGo {
            Label("None of your cards fits under 31", systemImage: "hand.raised")
        } else if model.playerToPlay {
            Label("Tap a card to play it", systemImage: "hand.tap")
        } else if model.computerThinking {
            Label("Computer is playing", systemImage: "ellipsis").symbolEffect(.variableColor)
        }
    }

    @ViewBuilder
    private var overlays: some View {
        if let text = model.hint ?? model.message {
            Text(model.hint != nil ? String(localized: "Hint: \(text)") : text)
                .font(.headline)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background(.ultraThinMaterial, in: .capsule)
                .shadow(radius: 8)
                .padding(.horizontal)
                .transition(.scale(scale: 0.9).combined(with: .opacity))
                .allowsHitTesting(false)
                .zIndex(5)
        }
        if let counted = model.showing {
            ShowCard(model: model, counted: counted).transition(.scale(scale: 0.9).combined(with: .opacity)).zIndex(6)
        }
        if let claim = model.claiming, model.showing == nil {
            ClaimCard(model: model, claim: claim).transition(.scale(scale: 0.9).combined(with: .opacity)).zIndex(6)
        }
        if model.showingResult, model.showing == nil, let result = model.match.results.last {
            ResultCard(model: model, result: result, leave: leave, rematch: rematch).transition(.opacity).zIndex(7)
        }
    }
}

extension EnvironmentValues {
    /// Marks the button for the main action, which `ControlButtonStyle` fills with the accent colour.
    @Entry var isProminent = false
}

/// The capsule buttons under the table. The main action is filled with the theme's accent colour.
struct ControlButtonStyle: ButtonStyle {
    let accent: Color
    /// Fill the available width, as the menu buttons do.
    var wide = false

    func makeBody(configuration: Configuration) -> some View { Face(configuration: configuration, accent: accent, wide: wide) }

    private struct Face: View {
        let configuration: Configuration
        let accent: Color
        let wide: Bool
        @Environment(\.isProminent) private var prominent
        @Environment(\.isEnabled) private var enabled

        var body: some View {
            configuration.label
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 18)
                .frame(minWidth: 108, maxWidth: wide ? .infinity : nil, minHeight: wide ? 52 : 46)
                .background(prominent ? AnyShapeStyle(accent) : AnyShapeStyle(.white.opacity(0.14)), in: .capsule)
                .foregroundStyle(prominent ? .black : .white)
                .opacity(enabled ? (configuration.isPressed ? 0.7 : 1) : 0.35)
                .contentShape(.capsule)
        }
    }
}
