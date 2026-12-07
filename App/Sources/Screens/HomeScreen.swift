import CribbageCore
import SwiftUI

/// The main menu.
struct HomeScreen: View {
    let canContinue: Bool
    let continueMatch: () -> Void
    let startMatch: () -> Void

    @Environment(AppSettings.self) private var settings
    /// `-demoHelp YES` opens the how-to-play page straight away, and `-demoSheet stats` any other, for screenshots.
    @State private var sheet: Sheet? = UserDefaults.standard.bool(forKey: "demoHelp") ? .rules : Sheet(rawValue: UserDefaults.standard.string(forKey: "demoSheet") ?? "")

    private enum Sheet: String, Identifiable {
        case newMatch, stats, settings, rules
        var id: String { rawValue }
    }

    var body: some View {
        GeometryReader { proxy in
            // Side by side whenever the space is wider than tall and wide enough for both; otherwise stacked.
            let landscape = proxy.size.width > proxy.size.height && proxy.size.width >= 560
            ZStack {
                LinearGradient(colors: settings.theme.backdrop, startPoint: .top, endPoint: .bottom).ignoresSafeArea()
                VStack(spacing: landscape ? 10 : 22) {
                    title(size: landscape ? 38 : 46)
                    let layout = landscape ? AnyLayout(HStackLayout(alignment: .center, spacing: 32)) : AnyLayout(VStackLayout(spacing: 22))
                    layout {
                        TablePreview()
                            .aspectRatio(1.5, contentMode: .fit)
                            // Bigger on big screens, but never so big that it crowds the buttons.
                            .frame(maxWidth: 560, maxHeight: landscape ? proxy.size.height * 0.66 : proxy.size.height * 0.36)
                            // On a short screen the picture gives way so the buttons always fit.
                            .layoutPriority(-1)
                        buttons
                    }
                }
                .padding(landscape ? 12 : 24)
            }
        }
        .preferredColorScheme(.dark)
        .tint(settings.theme.accent)
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .newMatch: NewMatchSheet(start: startMatch)
            case .stats: StatsScreen()
            case .settings: SettingsScreen()
            case .rules: RulesScreen()
            }
        }
    }

    private func title(size: CGFloat) -> some View {
        Text("Cribbage")
            .font(.system(size: size, weight: .bold, design: .serif))
            .foregroundStyle(LinearGradient(colors: [.white, settings.theme.accent], startPoint: .top, endPoint: .bottom))
            .minimumScaleFactor(0.6)
            .lineLimit(1)
    }

    private var buttons: some View {
        VStack(spacing: 12) {
            if canContinue {
                Button("Continue Match", systemImage: "play.fill", action: continueMatch).environment(\.isProminent, true)
            }
            Button("New Match", systemImage: "plus") { sheet = .newMatch }.environment(\.isProminent, !canContinue)
            HStack(spacing: 12) {
                Button("Stats", systemImage: "chart.bar.fill") { sheet = .stats }
                Button("How to Play", systemImage: "book.fill") { sheet = .rules }
            }
            Button("Settings", systemImage: "gearshape.fill") { sheet = .settings }
        }
        .buttonStyle(ControlButtonStyle(accent: settings.theme.accent, wide: true))
        .frame(maxWidth: 340)
    }
}

/// A pegboard and the best hand there is, as decoration: three fives and a jack, with the fourth five turned up.
struct TablePreview: View {
    @Environment(AppSettings.self) private var settings

    private static let hand: [Card] = ["5S", "5H", "JC", "5D", "5C"]

    var body: some View {
        GeometryReader { proxy in
            let boardHeight = PegboardLayout.thickness(forLength: proxy.size.width)
            let height = max(min(proxy.size.height - boardHeight - 14, proxy.size.width / 4.2 * 1.4), 20)
            let card = CGSize(width: height / 1.4, height: height)
            VStack(spacing: 14) {
                ZStack {
                    ForEach(Array(Self.hand.enumerated()), id: \.offset) { index, shown in
                        let spread = Double(index) - 2
                        CardView(card: shown, size: card, back: settings.theme.cardBack, ring: index == 4 ? settings.theme.accent : nil)
                            .rotationEffect(.degrees(spread * 9), anchor: .bottom)
                            .offset(x: spread * card.width * 0.55, y: abs(spread) * card.height * 0.04)
                    }
                }
                .frame(height: height)
                PegboardView(holes: [[29, 17], [24, 12]]).frame(height: boardHeight)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .accessibilityHidden(true)
    }
}
