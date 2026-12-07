import Foundation

public enum Suit: Int, Codable, Sendable, CaseIterable {
    case clubs, diamonds, hearts, spades

    /// The suit's pip, with a variation selector so it is never drawn as an emoji.
    public var symbol: String { ["♣\u{FE0E}", "♦\u{FE0E}", "♥\u{FE0E}", "♠\u{FE0E}"][rawValue] }
    public var name: String { ["clubs", "diamonds", "hearts", "spades"][rawValue] }
    public var isRed: Bool { self == .diamonds || self == .hearts }
}

/// One of the 52 cards. Ranks run from 1 (ace) to 13 (king).
public struct Card: Hashable, Sendable, Identifiable {
    /// 0...51: suit times thirteen, plus rank minus one.
    public let id: Int

    public init(_ rank: Int, _ suit: Suit) {
        precondition((1...13).contains(rank))
        id = suit.rawValue * 13 + rank - 1
    }

    init(id: Int) { self.id = id }

    public var rank: Int { id % 13 + 1 }
    public var suit: Suit { Suit(rawValue: id / 13)! }
    /// What the card counts for towards fifteen and thirty-one: face cards are ten, the ace is one.
    public var value: Int { min(rank, 10) }

    public var rankName: String {
        switch rank {
        case 1: "A"
        case 11: "J"
        case 12: "Q"
        case 13: "K"
        default: "\(rank)"
        }
    }

    /// For example "7♣".
    public var name: String { rankName + suit.symbol }

    /// For example "Seven of clubs".
    public var spokenName: String {
        let ranks = ["Ace", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Ten", "Jack", "Queen", "King"]
        return "\(ranks[rank - 1]) of \(suit.name)"
    }

    public static let deck: [Card] = (0..<52).map(Card.init(id:))
}

extension Card: Codable {
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let id = try container.decode(Int.self)
        guard (0..<52).contains(id) else { throw DecodingError.dataCorruptedError(in: container, debugDescription: "no card \(id)") }
        self.id = id
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(id)
    }
}

extension Card: ExpressibleByStringLiteral, CustomStringConvertible {
    /// A card written as rank then suit letter: "5H", "10S" or "TS", "JD", "AC".
    public init(stringLiteral text: String) {
        let ranks = ["A": 1, "T": 10, "J": 11, "Q": 12, "K": 13]
        let suits: [Character: Suit] = ["C": .clubs, "D": .diamonds, "H": .hearts, "S": .spades]
        let upper = text.uppercased()
        guard let suit = upper.last.flatMap({ suits[$0] }), let rank = ranks[String(upper.dropLast())] ?? Int(upper.dropLast()), (1...13).contains(rank) else {
            preconditionFailure("not a card: \(text)")
        }
        self.init(rank, suit)
    }

    public var description: String { name }
}

/// A small repeatable random number generator (SplitMix64), for tests and prepared positions.
public struct SeededGenerator: RandomNumberGenerator, Sendable {
    private var state: UInt64

    public init(seed: UInt64) { state = seed }

    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
