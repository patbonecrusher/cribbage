import CribbageCore
import SwiftUI

/// The score of a hand or crib at the show: its cards, what they made, and the total.
struct ShowCard: View {
    let model: GameModel
    let counted: Counted

    @Environment(AppSettings.self) private var settings

    private var title: String {
        let mine = counted.side == GameModel.player
        return counted.isCrib ? (mine ? String(localized: "Your crib") : String(localized: "Computer's crib")) : (mine ? String(localized: "Your hand") : String(localized: "Computer's hand"))
    }

    /// The items gathered into lines, such as "Fifteen × 3" for 6.
    static func lines(_ items: [ScoreItem]) -> [(text: String, points: Int)] {
        var lines: [(String, Int)] = []
        func times(_ text: String, _ count: Int) -> String { count > 1 ? "\(text) × \(count)" : text }
        let fifteens = items.filter { $0.kind == .fifteen }
        if !fifteens.isEmpty { lines.append((times(String(localized: "Fifteen"), fifteens.count), fifteens.count * 2)) }
        let pairs = items.filter { $0.kind == .pair }
        if !pairs.isEmpty { lines.append((times(String(localized: "Pair"), pairs.count), pairs.count * 2)) }
        for item in items where [.pairRoyal, .doublePairRoyal].contains(item.kind) { lines.append((item.localizedTitle, item.points)) }
        let runs = items.filter { $0.kind == .run }
        if let run = runs.first { lines.append((times(run.localizedTitle, runs.count), run.points * runs.count)) }
        for item in items where [.flush, .nobs].contains(item.kind) { lines.append((item.localizedTitle, item.points)) }
        return lines
    }

    /// How the player's own count compared with what the cards were worth.
    @ViewBuilder
    private func verdict(_ claimed: Int, of points: Int) -> some View {
        let muggins = model.counting == .muggins
        Group {
            if claimed == points {
                Label("You counted it right", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
            } else if claimed > points {
                Label("You counted \(claimed): \(claimed - points) too many", systemImage: "exclamationmark.circle.fill").foregroundStyle(.orange)
            } else if muggins {
                Label("You counted \(claimed) and peg \(claimed). Computer takes \(counted.muggins) for muggins.", systemImage: "exclamationmark.circle.fill")
                    .foregroundStyle(.orange)
            } else {
                Label("You counted \(claimed): you missed \(points - claimed)", systemImage: "exclamationmark.circle.fill").foregroundStyle(.orange)
            }
        }
        .font(.subheadline.weight(.semibold))
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityIdentifier("show-verdict")
    }

    var body: some View {
        let size = CGSize(width: 42, height: 59)
        let lines = Self.lines(counted.score.items)
        let points = counted.score.points
        VStack(spacing: 12) {
            Text(title).font(.title3.weight(.bold))
            HStack(spacing: 4) {
                ForEach(counted.cards.sorted { ($0.rank, $0.suit.rawValue) < ($1.rank, $1.suit.rawValue) }) { card in
                    CardView(card: card, size: size, back: settings.theme.cardBack)
                }
                // The starter, set a little apart.
                CardView(card: counted.starter, size: size, back: settings.theme.cardBack, ring: settings.theme.accent)
                    .padding(.leading, 8)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel((counted.cards + [counted.starter]).map(\.localizedSpokenName).joined(separator: ", "))
            VStack(spacing: 4) {
                ForEach(lines, id: \.text) { line in
                    HStack {
                        Text(line.text)
                        Spacer()
                        Text("\(line.points)").monospacedDigit()
                    }
                    .font(.subheadline)
                    .accessibilityElement(children: .combine)
                }
                if lines.isEmpty { Text("Nothing").font(.subheadline).foregroundStyle(.secondary) }
            }
            .frame(maxWidth: 220)
            Text(points == 1 ? String(localized: "1 point") : String(localized: "\(points) points"))
                .font(.system(size: 30, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(points > 0 ? settings.theme.accent : .secondary)
                .accessibilityIdentifier("show-total")
            if let claimed = counted.claimed { verdict(claimed, of: points) }
            Button("Continue", systemImage: "arrow.right", action: model.continueShow)
                .environment(\.isProminent, true)
                .buttonStyle(ControlButtonStyle(accent: settings.theme.accent))
        }
        .padding(20)
        .frame(maxWidth: 320)
        .background(.regularMaterial, in: .rect(cornerRadius: 22))
        .shadow(color: .black.opacity(0.5), radius: 20, y: 8)
        .padding()
    }
}

/// The player's hand or crib, waiting for them to say what it is worth.
struct ClaimCard: View {
    let model: GameModel
    let claim: GameModel.Claim

    @Environment(AppSettings.self) private var settings
    @State private var points = 0
    @State private var confirmingNothing = false

    /// Claims what the wheel says. A claim of nothing is checked first, since the wheel starts there and it is
    /// easy to tap the button without having counted. It is asked whatever the cards hold, so as not to give away
    /// whether they are worth anything.
    private func submit() {
        if points == 0 { confirmingNothing = true } else { model.claim(points) }
    }

    private var nothingMessage: String {
        if model.counting == .muggins {
            return claim.isCrib
                ? String(localized: "You have not counted your crib. If it is worth anything, the computer takes all of it.")
                : String(localized: "You have not counted your hand. If it is worth anything, the computer takes all of it.")
        }
        return claim.isCrib
            ? String(localized: "You have not counted your crib. Turn the wheel to what you think it is worth.")
            : String(localized: "You have not counted your hand. Turn the wheel to what you think it is worth.")
    }

    var body: some View {
        let size = CGSize(width: 42, height: 59)
        VStack(spacing: 10) {
            Text(claim.isCrib ? String(localized: "Count your crib") : String(localized: "Count your hand")).font(.title3.weight(.bold))
            HStack(spacing: 4) {
                ForEach(claim.cards.sorted { ($0.rank, $0.suit.rawValue) < ($1.rank, $1.suit.rawValue) }) { card in
                    CardView(card: card, size: size, back: settings.theme.cardBack)
                }
                // The starter, set a little apart.
                CardView(card: claim.starter, size: size, back: settings.theme.cardBack, ring: settings.theme.accent)
                    .padding(.leading, 8)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel((claim.cards + [claim.starter]).map(\.localizedSpokenName).joined(separator: ", "))
            // Nothing can be worth more than 29.
            Picker("Points", selection: $points) {
                ForEach(0...29, id: \.self) { Text("\($0)").tag($0) }
            }
            .pickerStyle(.wheel)
            .frame(width: 140, height: 124)
            .clipped()
            .accessibilityIdentifier("claim-points")
            if model.counting == .muggins {
                Text("Muggins: the computer takes what you miss.").font(.caption).foregroundStyle(.secondary)
            }
            Button(points == 1 ? String(localized: "Claim 1 Point") : String(localized: "Claim \(points) Points"), systemImage: "checkmark", action: submit)
                .environment(\.isProminent, true)
                .buttonStyle(ControlButtonStyle(accent: settings.theme.accent))
                .accessibilityIdentifier("claim")
        }
        .alert("Claim no points?", isPresented: $confirmingNothing) {
            Button("Count Again", role: .cancel) {}
            Button("Claim Nothing") { model.claim(0) }
        } message: {
            Text(nothingMessage)
        }
        .padding(20)
        .frame(maxWidth: 320)
        .background(.regularMaterial, in: .rect(cornerRadius: 22))
        .shadow(color: .black.opacity(0.5), radius: 20, y: 8)
        .padding()
    }
}
