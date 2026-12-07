import Foundation

public enum Level: Int, Codable, Sendable, CaseIterable, Identifiable {
    case beginner, casual, intermediate, advanced, expert

    public var id: Int { rawValue }

    public var name: String {
        switch self {
        case .beginner: "Beginner"
        case .casual: "Casual"
        case .intermediate: "Intermediate"
        case .advanced: "Advanced"
        case .expert: "Expert"
        }
    }

    public var blurb: String {
        switch self {
        case .beginner: "Knows the rules, throws away good cards."
        case .casual: "Plays sensibly but slips now and then."
        case .intermediate: "Works out every discard and takes every peg on offer."
        case .advanced: "Also weighs what each card it plays leaves for you."
        case .expert: "Plays the rest of the hand out in its head before each card."
        }
    }

    /// Random error added to the worth of each possible discard, in points. This is what makes the easy levels easy.
    var noise: Double { self == .beginner ? 3.0 : self == .casual ? 1.2 : 0 }
    /// How often a card is played without thinking at all.
    var carelessness: Double { self == .beginner ? 0.5 : self == .casual ? 0.15 : 0 }
}

/// The computer opponent.
public struct Bot: Sendable {
    public let level: Level

    public init(level: Level) {
        self.level = level
    }

    // MARK: The discard

    /// What one way of splitting six cards is expected to be worth.
    public struct DiscardOption: Sendable {
        public var discard: [Card]
        public var keep: [Card]
        /// The average the kept cards score over every starter that could turn up.
        public var hand: Double
        /// The average the crib scores with these two cards in it.
        public var crib: Double
    }

    /// Every way to lay away two of six cards, with its expected worth. Nothing is assumed about the cards that
    /// cannot be seen: each of the other 46 is equally likely to be the starter or in the opponent's discard.
    public static func discardOptions(_ hand: [Card]) -> [DiscardOption] {
        precondition(hand.count == 6)
        let rest = Card.deck.filter { !hand.contains($0) }
        var left = [Int](repeating: 0, count: 14)
        for card in rest { left[card.rank] += 1 }

        var options: [DiscardOption] = []
        for i in 0..<5 {
            for j in (i + 1)..<6 {
                let discard = [hand[i], hand[j]]
                let keep = hand.filter { !discard.contains($0) }
                var total = 0
                for starter in rest { total += Scoring.points(hand: keep, starter: starter, isCrib: false) }

                // The crib: the two discards, two cards from the opponent and the starter, by rank.
                var weighted = 0, ways = 0
                let base = ((discard[0].rank - 1) * 13 + discard[1].rank - 1) * 2197
                for a in 1...13 where left[a] > 0 {
                    for b in 1...13 where left[b] - (b == a ? 1 : 0) > 0 {
                        let pair = left[a] * (left[b] - (b == a ? 1 : 0))
                        for c in 1...13 {
                            let weight = pair * (left[c] - (c == a ? 1 : 0) - (c == b ? 1 : 0))
                            guard weight > 0 else { continue }
                            weighted += weight * Int(cribTable[base + ((a - 1) * 13 + b - 1) * 13 + c - 1])
                            ways += weight
                        }
                    }
                }
                options.append(DiscardOption(discard: discard, keep: keep, hand: Double(total) / Double(rest.count), crib: Double(weighted) / Double(max(ways, 1))))
            }
        }
        return options
    }

    /// The points for every five ranks, worked out once. Flushes and nobs are too rare in a crib to matter here.
    private static let cribTable: [UInt8] = {
        var table = [UInt8](repeating: 0, count: 13 * 13 * 13 * 13 * 13)
        var index = 0
        for a in 1...13 { for b in 1...13 { for c in 1...13 { for d in 1...13 { for e in 1...13 {
            table[index] = UInt8(Scoring.rankPoints([a, b, c, d, e]))
            index += 1
        } } } } }
        return table
    }()

    /// Chooses the two cards to lay away: the split that leaves the best hand, counting the crib for the dealer and
    /// against the other side.
    public func chooseDiscard<G: RandomNumberGenerator>(_ hand: [Card], isDealer: Bool, using rng: inout G) -> [Card] {
        var best: [Card] = []
        var bestWorth = -Double.infinity
        for option in Bot.discardOptions(hand) {
            var worth = option.hand + (isDealer ? option.crib : -option.crib)
            if level.noise > 0 { worth += level.noise * Double.gaussian(using: &rng) }
            if worth > bestWorth { bestWorth = worth; best = option.discard }
        }
        return best
    }

    // MARK: The play

    /// Chooses a card to play. The side must have at least one that fits.
    public func choosePlay<G: RandomNumberGenerator>(_ view: PegView, using rng: inout G) -> Card {
        let legal = view.playable
        precondition(!legal.isEmpty)
        guard legal.count > 1 else { return legal[0] }
        if level.carelessness > 0, Double.random(in: 0..<1, using: &rng) < level.carelessness { return legal.randomElement(using: &rng)! }

        switch level {
        case .beginner, .casual, .intermediate:
            return Bot.greedy(view.pile, legal)
        case .advanced:
            return careful(view, legal)
        case .expert:
            return playedOut(view, legal, using: &rng)
        }
    }

    /// The card that pegs the most right now. Between equals, the higher one, to keep small cards for later.
    static func greedy(_ pile: [Card], _ legal: [Card]) -> Card {
        var best = legal[0]
        var bestPoints = -1
        for card in legal {
            let points = Scoring.peggingPoints(pile + [card])
            if points > bestPoints || (points == bestPoints && card.value > best.value) { bestPoints = points; best = card }
        }
        return best
    }

    /// What a card pegs now, less what it is likely to give away to the opponent's reply.
    private func careful(_ view: PegView, _ legal: [Card]) -> Card {
        // The chance that any one unseen card is in the opponent's hand.
        let held = Double(view.opponentCards) / Double(max(view.unseen.count, 1))
        var best = legal[0]
        var bestWorth = -Double.infinity
        for card in legal {
            let pile = view.pile + [card]
            let count = view.count + card.value
            var worth = Double(Scoring.peggingPoints(pile)) + 0.005 * Double(card.value)
            if count < 31, !view.opponentPassed {
                var given = 0
                for reply in view.unseen where count + reply.value <= 31 { given += Scoring.peggingPoints(pile + [reply]) }
                worth -= held * Double(given)
            }
            if worth > bestWorth { bestWorth = worth; best = card }
        }
        return best
    }

    /// Deals the opponent many possible hands from the cards not yet seen, plays the rest of the hand out for each
    /// candidate, and picks the card that comes out furthest ahead on average.
    private func playedOut<G: RandomNumberGenerator>(_ view: PegView, _ legal: [Card], using rng: inout G) -> Card {
        var pool = view.unseen
        if view.opponentPassed {
            // An opponent who has said go holds nothing that fits.
            let unplayable = pool.filter { view.count + $0.value > 31 }
            if unplayable.count >= view.opponentCards { pool = unplayable }
        }
        var totals = [Double](repeating: 0, count: legal.count)
        for _ in 0..<48 {
            pool.shuffle(using: &rng)
            let theirs = Array(pool.prefix(view.opponentCards))
            for (index, card) in legal.enumerated() {
                totals[index] += Bot.playOut(view.simulation(opponentHand: theirs), first: card, for: view.side)
            }
        }
        var best = 0
        for index in legal.indices where totals[index] > totals[best] { best = index }
        return legal[best]
    }

    /// How far ahead `me` comes out of the rest of the play, starting with `first` and with both sides then taking
    /// whatever pegs most. Pegging out, or letting the opponent peg out, outweighs everything else.
    private static func playOut(_ start: Match, first: Card, for me: Side) -> Double {
        var match = start
        var net = 0
        var award = match.play(first)
        while true {
            if let award { net += award.side == me ? award.points : -award.points }
            guard case .play(let side) = match.phase else { break }
            award = match.mustGo(side) ? match.go() : match.play(greedy(match.pile, match.playable(side)))
        }
        if match.phase == .gameOver, let winner = match.results.last?.winner { net += winner == me ? 50 : -50 }
        return Double(net)
    }
}

extension Double {
    /// A normally distributed number with mean 0 and standard deviation 1.
    static func gaussian<G: RandomNumberGenerator>(using rng: inout G) -> Double {
        let u = Double.random(in: Double.leastNonzeroMagnitude...1, using: &rng), v = Double.random(in: 0..<1, using: &rng)
        return (-2 * log(u)).squareRoot() * cos(2 * .pi * v)
    }
}
