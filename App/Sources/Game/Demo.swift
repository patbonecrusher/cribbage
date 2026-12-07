import CribbageCore

/// Prepared positions opened with the `-demo <name>` launch argument, for screenshots and testing.
/// Add `-demoFrozen YES` to remove the pauses.
enum Demo {
    /// A match partly played, or nil if there is no demo of that name.
    ///
    /// All three are the same deal at different moments. The player deals and holds 4-5-5-6 with a jack and a king
    /// to lay away; the starter is a six, which makes the hand worth twenty-four.
    static func match(named name: String) -> Match? {
        guard ["discard", "pegging", "show"].contains(name) else { return nil }
        let mine: [Card] = ["4C", "5H", "5S", "6D", "JD", "KS"], theirs: [Card] = ["8C", "3S", "9S", "7H", "2D", "QH"]
        var match = Match(length: 3, skunksCount: true, pegs: [62, 57], score: [1, 0], dealer: GameModel.player)
        // The computer is dealt to first; the starter is the first card left in the pack.
        var deck: [Card] = zip(theirs, mine).flatMap { [$0, $1] }
        deck.append("6H")
        deck += Card.deck.filter { !deck.contains($0) }
        match.deal(deck: deck)
        if name == "discard" { return match }

        match.discard(GameModel.computer, ["2D", "QH"])
        match.discard(GameModel.player, ["JD", "KS"])
        match.cutStarter(at: 0)
        // Each side plays the first of these it holds that fits, and says go when none does.
        let script: [Card] = ["8C", "4C", "3S", "5H", "9S", "5S", "7H", "6D"]
        var plays = name == "pegging" ? 3 : script.count
        while plays > 0, case .play(let side) = match.phase {
            if match.mustGo(side) {
                match.go()
            } else if let card = script.first(where: { match.playable(side).contains($0) }) {
                match.play(card)
                plays -= 1
            }
        }
        // Count the computer's hand, so the next thing on screen is the player's.
        if match.phase == .show { match.countNext() }
        return match
    }
}
