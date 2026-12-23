import CribbageCore
import SwiftUI

/// The player's record against each level, and what the cards have given both sides.
struct StatsScreen: View {
    @Environment(StatsStore.self) private var stats
    @Environment(\.dismiss) private var dismiss
    @State private var confirmingReset = false

    var body: some View {
        NavigationStack {
            List {
                if stats.isEmpty {
                    ContentUnavailableView("No games yet", systemImage: "chart.bar", description: Text("Your results against each level will appear here."))
                } else {
                    ForEach(Level.allCases) { level in
                        let record = stats.record(for: level)
                        if record.gamesWon + record.gamesLost > 0 {
                            Section(level.localizedName) {
                                LabeledContent("Matches", value: String(localized: "\(record.matchesWon) won, \(record.matchesLost) lost"))
                                LabeledContent("Games", value: String(localized: "\(record.gamesWon) won, \(record.gamesLost) lost"))
                                LabeledContent("Skunks", value: String(localized: "\(record.skunksWon) given, \(record.skunksLost) taken"))
                            }
                        }
                    }
                    let counting = stats.counting
                    if counting.counted > 0 {
                        Section {
                            LabeledContent("Counted right", value: String(localized: "\(counting.exact) of \(counting.counted) (\(counting.accuracy.formatted(.percent.precision(.fractionLength(0)))))"))
                                .accessibilityIdentifier("stats-counting")
                            LabeledContent("Counted short", value: String(localized: "\(counting.under) times, \(counting.pointsMissed) points missed"))
                            LabeledContent("Counted over", value: String(localized: "\(counting.over) times, \(counting.pointsOver) points too many"))
                            LabeledContent("Points found", value: String(localized: "\(counting.pointsFound) of \(counting.pointsHeld) (\(counting.shareFound.formatted(.percent.precision(.fractionLength(0)))))"))
                            if counting.muggins > 0 { LabeledContent("Lost to muggins", value: String(localized: "\(counting.muggins) points")) }
                        } header: {
                            Text("Your counting")
                        } footer: {
                            Text("Hands and cribs you counted yourself, in matches where you chose to.")
                        }
                    }
                    Section {
                        cardRow(String(localized: "You"), stats.playerCards)
                        cardRow(String(localized: "Computer"), stats.computerCards)
                    } header: {
                        Text("Cards")
                    } footer: {
                        Text("Both sides are dealt from one pack, shuffled with the system random number generator. The computer never sees your cards, the crib or the pack: it chooses with the same information you have.")
                    }
                    Section { Button("Reset Statistics", role: .destructive) { confirmingReset = true } }
                }
            }
            .navigationTitle("Statistics")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .confirmationDialog("Erase all statistics?", isPresented: $confirmingReset, titleVisibility: .visible) {
                Button("Reset Statistics", role: .destructive, action: stats.reset)
            }
        }
        // A full page on an iPad, where the default sheet is a small box in the middle of the screen.
        .presentationSizing(.page)
        .preferredColorScheme(.dark)
    }

    private func cardRow(_ name: String, _ record: CardRecord) -> some View {
        func average(_ value: Double) -> String { value.formatted(.number.precision(.fractionLength(1))) }
        return LabeledContent(name) {
            VStack(alignment: .trailing) {
                Text("\(record.hands) hands, \(average(record.averageHand)) points on average")
                Text("\(record.cribs) cribs, \(average(record.averageCrib)) on average").foregroundStyle(.secondary)
                Text("\(average(record.peggedPerHand)) pegged a hand in the play").foregroundStyle(.secondary)
            }
            .font(.footnote)
        }
    }
}
