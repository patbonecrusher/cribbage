import CribbageCore

/// Where a card sits on screen.
enum Place: Hashable {
    /// On the pack, face down.
    case deck
    case hand(Side)
    /// In the row of played cards in the middle of the table.
    case table
    case crib
    /// Turned face up on top of the pack.
    case starter
}

/// One of the cards in play, tracked individually so it can be animated from place to place.
struct ShownCard: Identifiable, Equatable {
    let card: Card
    var place: Place
    /// Position among the cards in the same place, from the left.
    var index = 0
    /// How many cards share the place.
    var count = 1
    /// For a played card, which count it belongs to: 0 for the first run up to thirty-one, 1 for the next, and so on.
    var group = 0
    /// Whose card it is, where that shows: played cards sit a little towards their owner.
    var owner: Side?
    var faceUp = true
    /// A played card from a count that is over.
    var dimmed = false

    var id: Int { card.id }

    /// The cards laid out to match a position.
    static func layout(for match: Match) -> [ShownCard] {
        var out: [ShownCard] = []
        // Once the show starts the hands are picked up again and laid face up.
        let showing = match.counted > 0 || match.phase == .show
        for side in Side.allCases {
            var hand = showing ? match.kept(side) : match.hand(side)
            // The computer's cards stay in the order they were dealt, so their position gives nothing away.
            if side == GameModel.player || showing { hand.sort { ($0.rank, $0.suit.rawValue) < ($1.rank, $1.suit.rawValue) } }
            for (index, card) in hand.enumerated() {
                out.append(ShownCard(card: card, place: .hand(side), index: index, count: hand.count, owner: side, faceUp: side == GameModel.player || showing))
            }
        }

        let cribShown = match.counted == 3
        for (index, card) in match.crib.enumerated() {
            out.append(ShownCard(card: card, place: cribShown ? .table : .crib, index: index, count: match.crib.count, owner: cribShown ? match.dealer : nil, faceUp: cribShown))
        }

        if !showing {
            var group = 0, count = 0
            for (index, play) in match.table.enumerated() {
                // A card that would not have fitted under thirty-one started a new count.
                if count == 31 || count + play.card.value > 31 { group += 1; count = 0 }
                count += play.card.value
                out.append(ShownCard(card: play.card, place: .table, index: index, count: match.table.count, group: group, owner: play.side, dimmed: index < match.pileStart))
            }
        }
        if let starter = match.starter { out.append(ShownCard(card: starter, place: .starter)) }
        return out
    }
}
