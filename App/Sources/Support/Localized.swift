import CribbageCore
import Foundation

// The rules engine speaks English only. These give its names in the language of the device.

extension Level {
    var localizedName: String {
        switch self {
        case .beginner: String(localized: "Beginner")
        case .casual: String(localized: "Casual")
        case .intermediate: String(localized: "Intermediate")
        case .advanced: String(localized: "Advanced")
        case .expert: String(localized: "Expert")
        }
    }

    var localizedBlurb: String {
        switch self {
        case .beginner: String(localized: "Knows the rules, throws away good cards.")
        case .casual: String(localized: "Plays sensibly but slips now and then.")
        case .intermediate: String(localized: "Works out every discard and takes every peg on offer.")
        case .advanced: String(localized: "Also weighs what each card it plays leaves for you.")
        case .expert: String(localized: "Plays the rest of the hand out in its head before each card.")
        }
    }
}

extension ScoreItem {
    var localizedTitle: String {
        switch kind {
        case .fifteen: String(localized: "Fifteen")
        case .thirtyOne: String(localized: "Thirty-one")
        case .pair: String(localized: "Pair")
        case .pairRoyal: String(localized: "Three of a kind")
        case .doublePairRoyal: String(localized: "Four of a kind")
        case .run: String(localized: "Run of \(cards.count)")
        case .flush: String(localized: "Flush")
        case .nobs: String(localized: "His nobs")
        case .heels: String(localized: "His heels")
        case .go: String(localized: "Go")
        case .lastCard: String(localized: "Last card")
        }
    }
}

extension Card {
    /// For example "Seven of clubs", for VoiceOver.
    var localizedSpokenName: String {
        let ranks = [
            String(localized: "Ace"), String(localized: "Two"), String(localized: "Three"), String(localized: "Four"),
            String(localized: "Five"), String(localized: "Six"), String(localized: "Seven"), String(localized: "Eight"),
            String(localized: "Nine"), String(localized: "Ten"), String(localized: "Jack"), String(localized: "Queen"),
            String(localized: "King"),
        ]
        let suits = [String(localized: "clubs"), String(localized: "diamonds"), String(localized: "hearts"), String(localized: "spades")]
        return String(localized: "\(ranks[rank - 1]) of \(suits[suit.rawValue])")
    }
}

extension TableTheme {
    var localizedName: String {
        switch id {
        case "classic": String(localized: "Classic")
        case "midnight": String(localized: "Midnight")
        case "burgundy": String(localized: "Burgundy")
        case "slate": String(localized: "Slate")
        default: name
        }
    }
}
