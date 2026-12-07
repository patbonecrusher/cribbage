import Foundation

public enum Side: Int, Codable, Sendable, CaseIterable {
    case south, north

    public var opponent: Side { self == .south ? .north : .south }
}

public enum WinKind: Int, Codable, Sendable, Comparable {
    case single = 1, skunk, doubleSkunk
    public static func < (a: WinKind, b: WinKind) -> Bool { a.rawValue < b.rawValue }
}

public struct GameResult: Codable, Sendable, Equatable {
    public enum Reason: String, Codable, Sendable { case peggedOut, resigned }
    public var winner: Side
    public var kind: WinKind
    /// Where the loser's front peg stood when the game ended.
    public var loserScore: Int
    public var reason: Reason
    /// What the game counts for in the match.
    public var points: Int { kind.rawValue }
}

public enum Phase: Codable, Sendable, Equatable {
    /// A new match: each side cuts a card and the lower one deals first.
    case cut
    /// The dealer is about to deal six cards each.
    case deal
    /// Each side lays away two cards for the crib.
    case discard
    /// The crib is complete and the starter is about to be turned.
    case starter
    /// The play. The side must play a card, or say go if it has none that fits under thirty-one.
    case play(Side)
    /// The show: the non-dealer's hand, the dealer's hand and then the crib are counted in turn.
    case show
    case gameOver
}

/// A card on the table and who played it.
public struct Play: Codable, Sendable, Equatable {
    public var side: Side
    public var card: Card
}

/// Points pegged by one side for one event, with what they were for.
public struct Award: Sendable, Equatable {
    public var side: Side
    public var items: [ScoreItem]
    public var points: Int { items.reduce(0) { $0 + $1.points } }
}

/// A hand or crib that has just been counted.
public struct Counted: Sendable, Equatable {
    public var side: Side
    public var isCrib: Bool
    public var cards: [Card]
    public var starter: Card
    public var score: HandScore
    /// What the side said its cards were worth, when it counted them itself.
    public var claimed: Int?
    /// Points the side missed and the opponent pegged instead, under the muggins rule.
    public var muggins = 0
}

/// A match of cribbage for two: the pegs, the cards, whose turn it is, and the games won so far.
///
/// Every game is to 121. The match is to a number of games; with `skunksCount`, a win by a skunk (the loser short of
/// 91) counts as two games and by a double skunk (short of 61) as three.
public struct Match: Codable, Sendable {
    public static let target = 121
    public static let skunkLine = 91
    public static let doubleSkunkLine = 61

    public let length: Int
    public let skunksCount: Bool
    /// Games won in the match.
    public private(set) var score = [0, 0]
    /// Points pegged in the current game.
    public private(set) var pegs = [0, 0]
    public private(set) var dealer = Side.south
    /// Cards still held. After the discard these are the cards not yet played.
    fileprivate var hands: [[Card]] = [[], []]
    /// The four cards each side kept, for the show.
    fileprivate var kept: [[Card]] = [[], []]
    fileprivate var discards: [[Card]] = [[], []]
    /// The rest of the pack, from which the starter is cut.
    fileprivate var stock: [Card] = []
    public private(set) var starter: Card?
    /// Every card played this deal, in order.
    public private(set) var table: [Play] = []
    /// Where in `table` the current count began.
    public private(set) var pileStart = 0
    /// The side that has said go in the current count.
    public private(set) var passed: Side?
    /// How many of the three counts of the show are done.
    public private(set) var counted = 0
    public private(set) var phase = Phase.cut
    public private(set) var results: [GameResult] = []

    public init(length: Int, skunksCount: Bool) {
        self.length = max(1, length)
        self.skunksCount = skunksCount && length > 1
    }

    /// A match already under way and ready for `dealer` to deal. For tests and prepared positions.
    public init(length: Int, skunksCount: Bool, pegs: [Int], score: [Int] = [0, 0], dealer: Side) {
        self.init(length: length, skunksCount: skunksCount)
        self.pegs = pegs
        self.score = score
        self.dealer = dealer
        phase = .deal
    }

    // MARK: Reading the position

    public func score(_ side: Side) -> Int { score[side.rawValue] }
    public func pegs(_ side: Side) -> Int { pegs[side.rawValue] }
    public func hand(_ side: Side) -> [Card] { hands[side.rawValue] }
    public func kept(_ side: Side) -> [Card] { kept[side.rawValue] }
    public var crib: [Card] { discards[0] + discards[1] }
    public var winner: Side? { Side.allCases.first { score($0) >= length } }
    /// The result of the game just finished, while `phase` is `.gameOver`.
    public var lastResult: GameResult? { phase == .gameOver ? results.last : nil }

    /// The cards of the current count, in the order played.
    public var pile: [Card] { table[pileStart...].map(\.card) }
    public var count: Int { table[pileStart...].reduce(0) { $0 + $1.card.value } }

    public func canPlay(_ card: Card) -> Bool { count + card.value <= 31 }
    public func playable(_ side: Side) -> [Card] { hand(side).filter(canPlay) }
    /// True when it is the side's turn in the play and none of its cards fits.
    public func mustGo(_ side: Side) -> Bool { phase == .play(side) && playable(side).isEmpty }
    public func hasDiscarded(_ side: Side) -> Bool { discards[side.rawValue].count == 2 }

    // MARK: Dealing

    /// Cuts for the first deal. Returns each side's card; the lower one deals, and equal ranks cut again.
    @discardableResult
    public mutating func cutForDeal<G: RandomNumberGenerator>(using rng: inout G) -> (south: Card, north: Card) {
        precondition(phase == .cut)
        var south = Card.deck[0], north = Card.deck[0]
        repeat {
            south = Card.deck.randomElement(using: &rng)!
            north = Card.deck.randomElement(using: &rng)!
        } while south.rank == north.rank
        dealer = south.rank < north.rank ? .south : .north
        phase = .deal
        return (south, north)
    }

    public mutating func deal<G: RandomNumberGenerator>(using rng: inout G) {
        deal(deck: Card.deck.shuffled(using: &rng))
    }

    /// Deals from a pack in a given order: one card at a time, the non-dealer first.
    public mutating func deal(deck: [Card]) {
        precondition(phase == .deal && Set(deck).count == 52)
        // The deal passes to the other side after each hand.
        if counted == 3 { dealer = dealer.opponent }
        hands = [[], []]
        for (index, card) in deck.prefix(12).enumerated() {
            hands[(index.isMultiple(of: 2) ? dealer.opponent : dealer).rawValue].append(card)
        }
        stock = Array(deck.dropFirst(12))
        kept = [[], []]
        discards = [[], []]
        starter = nil
        table = []
        pileStart = 0
        passed = nil
        counted = 0
        phase = .discard
    }

    /// Lays two cards away to the crib. Either side may go first.
    public mutating func discard(_ side: Side, _ cards: [Card]) {
        precondition(phase == .discard && !hasDiscarded(side) && Set(cards).count == 2 && cards.allSatisfy(hand(side).contains))
        hands[side.rawValue].removeAll(where: cards.contains)
        discards[side.rawValue] = cards
        if hasDiscarded(side.opponent) {
            kept = hands
            phase = .starter
        }
    }

    /// Turns the starter. A jack is "his heels": two points for the dealer.
    @discardableResult
    public mutating func cutStarter<G: RandomNumberGenerator>(using rng: inout G) -> Award? {
        cutStarter(at: Int.random(in: 0..<stock.count, using: &rng))
    }

    @discardableResult
    public mutating func cutStarter(at index: Int) -> Award? {
        precondition(phase == .starter)
        let card = stock[index]
        starter = card
        phase = .play(dealer.opponent)
        guard card.rank == 11 else { return nil }
        return give(dealer, [ScoreItem(kind: .heels, cards: [card], points: 2)])
    }

    // MARK: The play

    /// Plays a card for the side whose turn it is. Returns what it pegged, if anything.
    @discardableResult
    public mutating func play(_ card: Card) -> Award? {
        guard case .play(let side) = phase, hand(side).contains(card), canPlay(card) else { preconditionFailure("cannot play \(card)") }
        let other = side.opponent
        hands[side.rawValue].removeAll { $0 == card }
        table.append(Play(side: side, card: card))
        var items = Scoring.pegging(pile)

        var next = Phase.play(other)
        var countEnds = count == 31
        if countEnds {
            // Thirty-one has already scored its two points.
        } else if !playable(other).isEmpty {
            next = .play(other)
        } else if !hand(other).isEmpty && passed != other {
            // The other side has cards but none fits: it must say go.
            next = .play(other)
        } else if !playable(side).isEmpty {
            next = .play(side)
        } else {
            // Nobody can add to the count: a point for the last card.
            let finished = hand(side).isEmpty && hand(other).isEmpty
            items.append(ScoreItem(kind: finished ? .lastCard : .go, cards: [card], points: 1))
            countEnds = true
        }
        if countEnds {
            pileStart = table.count
            passed = nil
            // The side that did not play the last card leads to the next count.
            next = !hand(other).isEmpty ? .play(other) : !hand(side).isEmpty ? .play(side) : .show
        }
        phase = next
        return items.isEmpty ? nil : give(side, items)
    }

    /// Says go for the side whose turn it is, which must have cards and none that fits. If the other side cannot
    /// play either, it pegs one for the go and the count starts again.
    @discardableResult
    public mutating func go() -> Award? {
        guard case .play(let side) = phase, !hand(side).isEmpty, playable(side).isEmpty else { preconditionFailure("cannot say go") }
        let other = side.opponent
        passed = side
        if !playable(other).isEmpty {
            phase = .play(other)
            return nil
        }
        pileStart = table.count
        passed = nil
        phase = .play(side)
        return give(other, [ScoreItem(kind: .go, cards: [], points: 1)])
    }

    // MARK: The show

    /// Whose cards are counted next, while `phase` is `.show`.
    public var nextToCount: (side: Side, isCrib: Bool) { (counted == 0 ? dealer.opponent : dealer, counted == 2) }

    /// Counts the next hand of the show and pegs it. After the crib the phase moves on to the next deal.
    ///
    /// With `claiming`, the hand is counted under the muggins rule: the side pegs what it claimed, or what the cards
    /// are really worth if that is less, and the opponent pegs whatever it missed.
    @discardableResult
    public mutating func countNext(claiming claim: Int? = nil) -> Counted {
        precondition(phase == .show)
        guard let starter else { preconditionFailure("no starter") }
        let (side, isCrib) = nextToCount
        let cards = isCrib ? crib : kept(side)
        let score = Scoring.score(hand: cards, starter: starter, isCrib: isCrib)
        counted += 1
        if counted == 3 { phase = .deal }
        guard let claim else {
            if score.points > 0 { _ = give(side, score.items) }
            return Counted(side: side, isCrib: isCrib, cards: cards, starter: starter, score: score)
        }
        let pegged = min(max(claim, 0), score.points)
        peg(side, pegged)
        // Nothing is taken from a side that has just pegged out.
        let missed = phase == .gameOver ? 0 : score.points - pegged
        peg(side.opponent, missed)
        return Counted(side: side, isCrib: isCrib, cards: cards, starter: starter, score: score, claimed: claim, muggins: missed)
    }

    // MARK: Games

    /// What giving up now would count for: more than a single game if the side is still short of the skunk line.
    public func resignationKind(_ side: Side) -> WinKind {
        guard skunksCount else { return .single }
        return pegs(side) < Match.doubleSkunkLine ? .doubleSkunk : pegs(side) < Match.skunkLine ? .skunk : .single
    }

    public mutating func resign(_ side: Side) {
        guard phase != .gameOver else { return }
        finish(winner: side.opponent, reason: .resigned)
    }

    /// Starts the next game of the match. The loser of the last game deals first.
    public mutating func startNextGame() {
        guard phase == .gameOver, winner == nil, let last = results.last else { return }
        pegs = [0, 0]
        hands = [[], []]
        kept = [[], []]
        discards = [[], []]
        stock = []
        starter = nil
        table = []
        pileStart = 0
        passed = nil
        counted = 0
        dealer = last.winner.opponent
        phase = .deal
    }

    /// Pegs the points. Reaching 121 ends the game at once, whatever was still to be played or counted.
    private mutating func give(_ side: Side, _ items: [ScoreItem]) -> Award {
        let award = Award(side: side, items: items)
        peg(side, award.points)
        return award
    }

    private mutating func peg(_ side: Side, _ points: Int) {
        guard phase != .gameOver, points > 0 else { return }
        pegs[side.rawValue] = min(pegs[side.rawValue] + points, Match.target)
        if pegs[side.rawValue] >= Match.target { finish(winner: side, reason: .peggedOut) }
    }

    private mutating func finish(winner: Side, reason: GameResult.Reason) {
        let result = GameResult(winner: winner, kind: resignationKind(winner.opponent), loserScore: pegs(winner.opponent), reason: reason)
        results.append(result)
        score[winner.rawValue] += result.points
        phase = .gameOver
    }
}

// MARK: What one side can see

/// The play as one side sees it: its own cards, the table, and how many cards the opponent still holds.
/// The bot is only ever given this, so it cannot look at the other hand, the crib or the pack.
public struct PegView: Sendable {
    public let side: Side
    public let hand: [Card]
    /// The cards of the current count.
    public let pile: [Card]
    public let count: Int
    /// Every card this side has not seen: the opponent's hand and discards, and the rest of the pack.
    public let unseen: [Card]
    public let opponentCards: Int
    public let opponentPassed: Bool
    /// The match with everything hidden from this side removed.
    fileprivate let state: Match

    public var playable: [Card] { hand.filter { count + $0.value <= 31 } }

    /// The match as it would stand if the opponent held these cards, for playing the rest of the hand out.
    func simulation(opponentHand: [Card]) -> Match {
        var match = state
        match.hands[side.opponent.rawValue] = opponentHand
        return match
    }
}

extension Match {
    public func view(for side: Side) -> PegView {
        let other = side.opponent
        var known = Set(kept(side) + hand(side) + discards[side.rawValue] + table.map(\.card))
        if let starter { known.insert(starter) }
        var state = self
        state.hands[other.rawValue] = []
        state.kept = [[], []]
        state.discards = [[], []]
        state.stock = []
        return PegView(side: side, hand: hand(side), pile: pile, count: count, unseen: Card.deck.filter { !known.contains($0) },
                       opponentCards: hand(other).count, opponentPassed: passed == other, state: state)
    }
}
