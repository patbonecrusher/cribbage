import CribbageCore
import SwiftUI

/// The end of a game or of the match: who won, by how much, and the score.
struct ResultCard: View {
    let model: GameModel
    let result: GameResult
    let leave: () -> Void
    let rematch: () -> Void

    @Environment(AppSettings.self) private var settings
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var playerWon: Bool { result.winner == GameModel.player }
    private var matchOver: Bool { model.match.winner != nil }
    private var single: Bool { model.match.length == 1 }

    private var headline: String {
        if matchOver && !single { return playerWon ? String(localized: "You win the match!") : String(localized: "Computer wins the match") }
        return playerWon ? (single ? String(localized: "You win!") : String(localized: "You win the game")) : (single ? String(localized: "Computer wins") : String(localized: "Computer wins the game"))
    }

    private var detail: String {
        var text = result.reason == .resigned ? String(localized: "You resigned.") : String(localized: "121 to \(result.loserScore).")
        switch result.kind {
        case .single: break
        case .skunk: text += " " + String(localized: "A skunk: it counts as 2 games.")
        case .doubleSkunk: text += " " + String(localized: "A double skunk: it counts as 3 games.")
        }
        return text
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea()
            if matchOver && playerWon && !reduceMotion {
                ConfettiView(colors: [settings.theme.accent, settings.theme.pegA[0], settings.theme.pegB[0], .white])
            }
            VStack(spacing: 14) {
                Image(systemName: matchOver ? (playerWon ? "trophy.fill" : "flag.checkered") : (playerWon ? "star.fill" : "circle.slash"))
                    .font(.system(size: 40))
                    .foregroundStyle(playerWon ? settings.theme.accent : .secondary)
                    .accessibilityHidden(true)
                Text(headline).font(.title2.weight(.bold)).multilineTextAlignment(.center)
                Text(detail).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                if !single {
                    HStack(spacing: 18) {
                        score(String(localized: "You"), model.match.score(GameModel.player))
                        Text("–").font(.title).foregroundStyle(.secondary).accessibilityHidden(true)
                        score(String(localized: "Computer"), model.match.score(GameModel.computer))
                    }
                    if !matchOver { Text("Playing to \(model.match.length) games").font(.caption).foregroundStyle(.secondary) }
                }
                HStack(spacing: 10) {
                    if matchOver {
                        Button("Menu", action: leave)
                        Button(single ? String(localized: "New Game") : String(localized: "New Match"), action: rematch).environment(\.isProminent, true)
                    } else {
                        Button("Next Game", action: model.nextGame).environment(\.isProminent, true)
                    }
                }
                .buttonStyle(ControlButtonStyle(accent: settings.theme.accent))
                .padding(.top, 4)
            }
            .padding(22)
            .frame(maxWidth: 330)
            .background(.regularMaterial, in: .rect(cornerRadius: 24))
            .shadow(color: .black.opacity(0.5), radius: 24, y: 10)
            .padding()
        }
    }

    private func score(_ name: String, _ value: Int) -> some View {
        VStack(spacing: 0) {
            Text("\(value)").font(.system(size: 40, weight: .bold, design: .rounded).monospacedDigit())
            Text(name).font(.caption).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}
