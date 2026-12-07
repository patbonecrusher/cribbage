import Foundation

/// One thing that scored: a fifteen, a pair, a run and so on, with the cards that made it.
public struct ScoreItem: Codable, Sendable, Equatable {
    public enum Kind: String, Codable, Sendable {
        case fifteen, thirtyOne, pair, pairRoyal, doublePairRoyal, run, flush, nobs, heels, go, lastCard
    }

    public var kind: Kind
    public var cards: [Card]
    public var points: Int

    public init(kind: Kind, cards: [Card], points: Int) {
        self.kind = kind; self.cards = cards; self.points = points
    }

    public var title: String {
        switch kind {
        case .fifteen: "Fifteen"
        case .thirtyOne: "Thirty-one"
        case .pair: "Pair"
        case .pairRoyal: "Three of a kind"
        case .doublePairRoyal: "Four of a kind"
        case .run: "Run of \(cards.count)"
        case .flush: "Flush"
        case .nobs: "His nobs"
        case .heels: "His heels"
        case .go: "Go"
        case .lastCard: "Last card"
        }
    }
}

/// Everything a hand or crib scored at the show.
public struct HandScore: Sendable, Equatable {
    public var items: [ScoreItem]
    public var points: Int { items.reduce(0) { $0 + $1.points } }
}

public enum Scoring {
    // MARK: The show

    /// Fifteens, pairs and runs among cards given by rank alone. Suits only matter for flushes and nobs.
    static func rankPoints(_ ranks: [Int]) -> Int {
        var counts = [Int](repeating: 0, count: 15)
        // ways[s] is the number of combinations seen so far that add up to s.
        var ways = [Int](repeating: 0, count: 16)
        ways[0] = 1
        for rank in ranks {
            counts[rank] += 1
            let value = min(rank, 10)
            for sum in stride(from: 15, through: value, by: -1) { ways[sum] += ways[sum - value] }
        }
        var points = ways[15] * 2
        var run = 0, combinations = 1
        // Rank 14 is always empty, so the last run is counted too.
        for rank in 1...14 {
            let count = counts[rank]
            points += count * (count - 1)
            if count > 0 {
                run += 1
                combinations *= count
            } else {
                if run >= 3 { points += run * combinations }
                run = 0
                combinations = 1
            }
        }
        return points
    }

    /// What four cards score with the starter. A crib needs all five cards of a suit for a flush.
    public static func points(hand: [Card], starter: Card, isCrib: Bool) -> Int {
        var points = rankPoints(hand.map(\.rank) + [starter.rank])
        if let suit = hand.first?.suit, hand.allSatisfy({ $0.suit == suit }) {
            if starter.suit == suit { points += hand.count + 1 } else if !isCrib { points += hand.count }
        }
        if hand.contains(where: { $0.rank == 11 && $0.suit == starter.suit }) { points += 1 }
        return points
    }

    /// The same score as `points`, itemised for display.
    public static func score(hand: [Card], starter: Card, isCrib: Bool) -> HandScore {
        let all = hand + [starter]
        var items: [ScoreItem] = []

        for mask in 1..<(1 << all.count) {
            let picked = all.indices.filter { mask >> $0 & 1 == 1 }.map { all[$0] }
            if picked.count >= 2, picked.reduce(0, { $0 + $1.value }) == 15 {
                items.append(ScoreItem(kind: .fifteen, cards: picked, points: 2))
            }
        }

        let byRank = Dictionary(grouping: all, by: \.rank)
        for rank in byRank.keys.sorted() {
            let same = byRank[rank]!
            switch same.count {
            case 2: items.append(ScoreItem(kind: .pair, cards: same, points: 2))
            case 3: items.append(ScoreItem(kind: .pairRoyal, cards: same, points: 6))
            case 4: items.append(ScoreItem(kind: .doublePairRoyal, cards: same, points: 12))
            default: break
            }
        }

        var rank = 1
        while rank <= 13 {
            var end = rank
            while end <= 13, byRank[end] != nil { end += 1 }
            if end - rank >= 3 {
                // With a pair inside the run there is one run for each way of choosing the cards.
                var runs: [[Card]] = [[]]
                for step in rank..<end { runs = runs.flatMap { run in byRank[step]!.map { run + [$0] } } }
                items += runs.map { ScoreItem(kind: .run, cards: $0, points: $0.count) }
            }
            rank = max(end, rank + 1)
        }

        if let suit = hand.first?.suit, hand.allSatisfy({ $0.suit == suit }) {
            if starter.suit == suit {
                items.append(ScoreItem(kind: .flush, cards: all, points: all.count))
            } else if !isCrib {
                items.append(ScoreItem(kind: .flush, cards: hand, points: hand.count))
            }
        }
        if let jack = hand.first(where: { $0.rank == 11 && $0.suit == starter.suit }) {
            items.append(ScoreItem(kind: .nobs, cards: [jack], points: 1))
        }
        return HandScore(items: items)
    }

    // MARK: The play

    /// What the last card of `pile` scores in the play: fifteen, thirty-one, pairs and runs.
    /// `pile` is every card played since the count last started from nothing, in order.
    public static func pegging(_ pile: [Card]) -> [ScoreItem] {
        guard let last = pile.last else { return [] }
        var items: [ScoreItem] = []
        let count = pile.reduce(0) { $0 + $1.value }
        if count == 15 { items.append(ScoreItem(kind: .fifteen, cards: pile, points: 2)) }
        if count == 31 { items.append(ScoreItem(kind: .thirtyOne, cards: pile, points: 2)) }

        let same = pile.reversed().prefix { $0.rank == last.rank }.count
        switch same {
        case 2: items.append(ScoreItem(kind: .pair, cards: pile.suffix(2), points: 2))
        case 3: items.append(ScoreItem(kind: .pairRoyal, cards: pile.suffix(3), points: 6))
        case 4: items.append(ScoreItem(kind: .doublePairRoyal, cards: pile.suffix(4), points: 12))
        default: break
        }

        // The longest run made by the last few cards, in any order.
        if pile.count >= 3 {
            for length in stride(from: pile.count, through: 3, by: -1) {
                let tail = Array(pile.suffix(length))
                let ranks = Set(tail.map(\.rank))
                if ranks.count == length, ranks.max()! - ranks.min()! == length - 1 {
                    items.append(ScoreItem(kind: .run, cards: tail, points: length))
                    break
                }
            }
        }
        return items
    }

    /// The points for the last card of `pile`, without the detail.
    static func peggingPoints(_ pile: [Card]) -> Int {
        pegging(pile).reduce(0) { $0 + $1.points }
    }
}
