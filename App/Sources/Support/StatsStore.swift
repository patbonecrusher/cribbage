import CribbageCore
import Observation
import SwiftUI

/// The player's record against one level of the computer.
struct LevelRecord: Codable, Equatable {
    var matchesWon = 0, matchesLost = 0
    var gamesWon = 0, gamesLost = 0
    var skunksWon = 0, skunksLost = 0
}

/// What the cards have given one side, so anyone who suspects the computer's luck can check.
struct CardRecord: Codable, Equatable {
    var hands = 0, handPoints = 0
    var cribs = 0, cribPoints = 0
    var pegged = 0

    var averageHand: Double { hands == 0 ? 0 : Double(handPoints) / Double(hands) }
    var averageCrib: Double { cribs == 0 ? 0 : Double(cribPoints) / Double(cribs) }
    var peggedPerHand: Double { hands == 0 ? 0 : Double(pegged) / Double(hands) }
}

/// How well the player has counted their own hands and cribs.
struct CountingRecord: Codable, Equatable {
    /// Hands and cribs the player has counted.
    var counted = 0
    var exact = 0, under = 0, over = 0
    /// What those cards were really worth, and how much of it the player found.
    var pointsHeld = 0, pointsFound = 0
    /// Points claimed that were not there.
    var pointsOver = 0
    /// Points the computer took under the muggins rule.
    var muggins = 0

    var accuracy: Double { counted == 0 ? 0 : Double(exact) / Double(counted) }
    var pointsMissed: Int { pointsHeld - pointsFound }
    var shareFound: Double { pointsHeld == 0 ? 1 : Double(pointsFound) / Double(pointsHeld) }
}

/// Lifetime statistics, kept in UserDefaults.
@MainActor @Observable
final class StatsStore {
    private struct Saved: Codable {
        var levels: [Int: LevelRecord] = [:]
        var playerCards = CardRecord(), computerCards = CardRecord()
        /// Missing from statistics saved before hands could be counted by the player.
        var counting: CountingRecord?
    }

    private var saved = Saved() { didSet { if let data = try? JSONEncoder().encode(saved) { defaults.set(data, forKey: "stats") } } }
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: "stats"), let decoded = try? JSONDecoder().decode(Saved.self, from: data) { saved = decoded }
    }

    func record(for level: Level) -> LevelRecord { saved.levels[level.rawValue] ?? LevelRecord() }
    var playerCards: CardRecord { saved.playerCards }
    var computerCards: CardRecord { saved.computerCards }
    var counting: CountingRecord { saved.counting ?? CountingRecord() }
    var isEmpty: Bool { saved.levels.isEmpty && saved.playerCards.hands == 0 && saved.computerCards.hands == 0 }

    /// A hand or crib counted at the show.
    func addCount(_ points: Int, isCrib: Bool, player: Bool) {
        var record = player ? saved.playerCards : saved.computerCards
        if isCrib { record.cribs += 1; record.cribPoints += points } else { record.hands += 1; record.handPoints += points }
        if player { saved.playerCards = record } else { saved.computerCards = record }
    }

    /// A hand or crib the player counted: what they said, what it was worth, and what the computer took for it.
    func addClaim(_ claimed: Int, worth points: Int, muggins: Int) {
        var record = counting
        record.counted += 1
        if claimed == points { record.exact += 1 } else if claimed < points { record.under += 1 } else { record.over += 1 }
        record.pointsHeld += points
        record.pointsFound += min(claimed, points)
        record.pointsOver += max(claimed - points, 0)
        record.muggins += muggins
        saved.counting = record
    }

    /// Points pegged in the play, including his heels.
    func addPegging(_ points: Int, player: Bool) {
        if player { saved.playerCards.pegged += points } else { saved.computerCards.pegged += points }
    }

    func addGame(_ result: GameResult, level: Level, playerWon: Bool, matchOver: Bool) {
        var record = record(for: level)
        if playerWon {
            record.gamesWon += 1
            if result.kind != .single { record.skunksWon += 1 }
            if matchOver { record.matchesWon += 1 }
        } else {
            record.gamesLost += 1
            if result.kind != .single { record.skunksLost += 1 }
            if matchOver { record.matchesLost += 1 }
        }
        saved.levels[level.rawValue] = record
    }

    func reset() { saved = Saved() }
}
