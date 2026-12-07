import XCTest
@testable import CribbageCore

final class RulesTests: XCTestCase {
    func points(_ hand: [Card], _ starter: Card, crib: Bool = false) -> Int {
        let itemised = Scoring.score(hand: hand, starter: starter, isCrib: crib).points
        XCTAssertEqual(itemised, Scoring.points(hand: hand, starter: starter, isCrib: crib), "itemised and quick counts differ")
        return itemised
    }

    /// A pack with chosen hands on top, dealt non-dealer first, and the starter as the first card of the stock.
    func deck(nonDealer: [Card], dealer: [Card], starter: Card) -> [Card] {
        var deck: [Card] = []
        for index in 0..<6 { deck += [nonDealer[index], dealer[index]] }
        deck.append(starter)
        return deck + Card.deck.filter { !deck.contains($0) }
    }

    // MARK: The show

    func testFamousHands() {
        XCTAssertEqual(points(["5H", "5S", "5D", "JC"], "5C"), 29)
        XCTAssertEqual(points(["5H", "5S", "5D", "5C"], "KC"), 28)
        XCTAssertEqual(points(["7H", "7S", "8D", "8C"], "9C"), 24)
        XCTAssertEqual(points(["4H", "5S", "5D", "6C"], "6H"), 24)
        XCTAssertEqual(points(["2H", "4S", "6D", "8C"], "KC"), 0)
        // A double run of four and its pair; nothing adds up to fifteen.
        XCTAssertEqual(points(["AH", "2S", "3D", "4C"], "4H"), 2 * 4 + 2)
    }

    func testFlushes() {
        XCTAssertEqual(points(["2H", "4H", "6H", "8H"], "KS"), 4)
        XCTAssertEqual(points(["2H", "4H", "6H", "8H"], "KH"), 5)
        XCTAssertEqual(points(["2H", "4H", "6H", "8H"], "KS", crib: true), 0, "a crib needs all five")
        XCTAssertEqual(points(["2H", "4H", "6H", "8H"], "KH", crib: true), 5)
        XCTAssertEqual(points(["2H", "4H", "6H", "8S"], "KH"), 0)
    }

    func testNobs() {
        XCTAssertEqual(points(["JH", "2S", "8D", "KC"], "4H"), 1)
        XCTAssertEqual(points(["JH", "2S", "8D", "KC"], "4S"), 0)
        XCTAssertEqual(points(["4H", "2S", "8D", "KC"], "JH"), 0, "the jack must be in the hand")
    }

    func testItemisedCountAgreesWithQuickCount() {
        var rng = SeededGenerator(seed: 7)
        for _ in 0..<3000 {
            let cards = Array(Card.deck.shuffled(using: &rng).prefix(5))
            _ = points(Array(cards.prefix(4)), cards[4], crib: Bool.random(using: &rng))
        }
    }

    // MARK: The play

    func pegging(_ pile: [Card]) -> Int { Scoring.pegging(pile).reduce(0) { $0 + $1.points } }

    func testPegging() {
        XCTAssertEqual(pegging(["4H", "5S", "6D"]), 5, "a run of three that makes fifteen")
        XCTAssertEqual(pegging(["6H", "4S", "5D"]), 5, "runs count in any order")
        XCTAssertEqual(pegging(["5H", "6S", "4D", "7C"]), 4)
        XCTAssertEqual(pegging(["3H", "4S", "4D", "5C"]), 0, "a pair breaks the run")
        XCTAssertEqual(pegging(["7H", "7S"]), 2)
        XCTAssertEqual(pegging(["7H", "7S", "7D"]), 6)
        XCTAssertEqual(pegging(["7H", "7S", "7D", "7C"]), 12)
        XCTAssertEqual(pegging(["KH", "JS"]), 0, "tens of different rank are not a pair")
        XCTAssertEqual(pegging(["KH", "JS", "QS", "AD"]), 2, "thirty-one")
        XCTAssertEqual(pegging(["9H", "2S", "3D", "AC"]), 5, "fifteen and a run of three")
    }

    func testGoAndLastCard() {
        // North leads. Nothing pairs, runs or makes fifteen until the plays checked below.
        var match = Match(length: 1, skunksCount: false, pegs: [0, 0], dealer: .south)
        match.deal(deck: deck(nonDealer: ["KH", "QS", "5D", "AC", "2H", "3H"], dealer: ["10C", "9D", "8S", "2C", "4D", "6D"], starter: "7H"))
        match.discard(.north, ["2H", "3H"])
        XCTAssertEqual(match.phase, .discard)
        match.discard(.south, ["4D", "6D"])
        XCTAssertEqual(match.phase, .starter)
        XCTAssertNil(match.cutStarter(at: 0))
        XCTAssertEqual(match.starter, "7H")
        XCTAssertEqual(match.phase, .play(.north))

        XCTAssertNil(match.play("KH"))
        XCTAssertNil(match.play("10C"))
        XCTAssertNil(match.play("QS"))
        XCTAssertEqual(match.count, 30)
        XCTAssertTrue(match.mustGo(.south))
        XCTAssertNil(match.go(), "north can still play its ace")
        XCTAssertEqual(match.phase, .play(.north))
        XCTAssertEqual(match.play("AC")?.items.map(\.kind), [.thirtyOne])
        XCTAssertEqual(match.count, 0)
        XCTAssertEqual(match.phase, .play(.south), "the side that did not play the last card leads")

        XCTAssertNil(match.play("9D"))
        XCTAssertNil(match.play("5D"))
        XCTAssertNil(match.play("8S"))
        XCTAssertEqual(match.phase, .play(.south), "north is out of cards, so south plays on")
        XCTAssertEqual(match.play("2C")?.items.map(\.kind), [.lastCard])
        XCTAssertEqual(match.phase, .show)
        XCTAssertEqual(match.pegs, [1, 2])
    }

    func testGoWhenNeitherCanPlay() {
        var match = Match(length: 1, skunksCount: false, pegs: [0, 0], dealer: .south)
        match.deal(deck: deck(nonDealer: ["KH", "QS", "9D", "8C", "2H", "3H"], dealer: ["10C", "9S", "8S", "7C", "4D", "6D"], starter: "AH"))
        match.discard(.north, ["2H", "3H"])
        match.discard(.south, ["4D", "6D"])
        match.cutStarter(at: 0)
        match.play("KH"); match.play("10C"); match.play("QS")
        // 30: south says go, north cannot play either and pegs one.
        let award = match.go()
        XCTAssertEqual(award?.side, .north)
        XCTAssertEqual(award?.items.map(\.kind), [.go])
        XCTAssertEqual(match.count, 0)
        XCTAssertEqual(match.phase, .play(.south))
        XCTAssertEqual(match.pegs, [0, 1])
    }

    func testHeels() {
        var match = Match(length: 1, skunksCount: false, pegs: [10, 20], dealer: .north)
        match.deal(deck: deck(nonDealer: ["KH", "QS", "9D", "8C", "2H", "3H"], dealer: ["10C", "9S", "8S", "7C", "4D", "6D"], starter: "JD"))
        match.discard(.south, ["2H", "3H"])
        match.discard(.north, ["4D", "6D"])
        XCTAssertEqual(match.cutStarter(at: 0)?.points, 2)
        XCTAssertEqual(match.pegs, [10, 22])
        XCTAssertEqual(match.phase, .play(.south))
    }

    // MARK: Games and matches

    func testShowOrderAndPeggingOutEndsTheGameAtOnce() {
        // South deals and needs two; north needs four and counts first with a hand worth plenty.
        var match = Match(length: 3, skunksCount: true, pegs: [119, 117], dealer: .south)
        match.deal(deck: deck(nonDealer: ["7H", "7S", "8D", "8C", "KH", "KD"], dealer: ["AC", "3S", "6S", "QC", "9D", "JD"], starter: "9C"))
        match.discard(.north, ["KH", "KD"])
        match.discard(.south, ["9D", "JD"])
        match.cutStarter(at: 0)
        // Play so that nobody pegs more than the odd point: 7 3 | 7 A | 8 6 | 8 Q would make fifteens, so check as we go.
        var pegged = [0, 0]
        while case .play(let side) = match.phase {
            let award = match.mustGo(side) ? match.go() : match.play(match.playable(side).max { $0.value < $1.value }!)
            if let award { pegged[award.side.rawValue] += award.points }
            if match.phase == .gameOver { break }
        }
        guard match.phase == .show else { return XCTAssertEqual(match.phase, .gameOver) }
        let counted = match.countNext()
        XCTAssertEqual(counted.side, .north, "the non-dealer counts first")
        XCTAssertEqual(counted.score.points, 24)
        XCTAssertEqual(match.phase, .gameOver)
        XCTAssertEqual(match.pegs(.north), 121)
        XCTAssertEqual(match.lastResult?.kind, .single)
        XCTAssertNil(match.winner)
        match.startNextGame()
        XCTAssertEqual(match.dealer, .south, "the loser deals the next game")
        XCTAssertEqual(match.pegs, [0, 0])
        XCTAssertEqual(match.phase, .deal)
    }

    /// A match at the show, with north to count a hand worth 24 and nobody near the end.
    func matchAtShow(pegs: [Int] = [10, 10]) -> Match {
        var match = Match(length: 3, skunksCount: true, pegs: pegs, dealer: .south)
        match.deal(deck: deck(nonDealer: ["7H", "7S", "8D", "8C", "KH", "KD"], dealer: ["AC", "3S", "6S", "QC", "9D", "JD"], starter: "9C"))
        match.discard(.north, ["KH", "KD"])
        match.discard(.south, ["9D", "JD"])
        match.cutStarter(at: 0)
        while case .play(let side) = match.phase {
            if match.mustGo(side) { match.go() } else { match.play(match.playable(side).max { $0.value < $1.value }!) }
        }
        return match
    }

    func testMuggins() {
        let start = matchAtShow()
        XCTAssertEqual(start.phase, .show)
        let north = start.pegs(.north), south = start.pegs(.south)

        var match = start
        var counted = match.countNext(claiming: 20)
        XCTAssertEqual(counted.score.points, 24)
        XCTAssertEqual(counted.muggins, 4)
        XCTAssertEqual(match.pegs(.north), north + 20, "the side pegs only what it claimed")
        XCTAssertEqual(match.pegs(.south), south + 4, "and the opponent takes the rest")

        match = start
        counted = match.countNext(claiming: 28)
        XCTAssertEqual(counted.muggins, 0)
        XCTAssertEqual(match.pegs(.north), north + 24, "claiming too much pegs what the cards are worth")
        XCTAssertEqual(match.pegs(.south), south)

        match = start
        counted = match.countNext(claiming: 24)
        XCTAssertEqual(counted.claimed, 24)
        XCTAssertEqual(match.pegs, [south, north + 24])

        // A claim that pegs out wins, and nothing is taken for what was missed.
        match = matchAtShow(pegs: [10, 101])
        guard match.phase == .show else { return XCTFail("pegged out in the play") }
        let before = match.pegs(.south)
        counted = match.countNext(claiming: 22)
        XCTAssertEqual(match.phase, .gameOver)
        XCTAssertEqual(counted.muggins, 0)
        XCTAssertEqual(match.pegs(.south), before)
    }

    func testSkunks() {
        var match = Match(length: 5, skunksCount: true, pegs: [80, 100], dealer: .south)
        match.resign(.south)
        XCTAssertEqual(match.lastResult?.kind, .skunk)
        XCTAssertEqual(match.score, [0, 2])
        match.startNextGame()
        match.resign(.north)
        XCTAssertEqual(match.lastResult?.kind, .doubleSkunk)
        XCTAssertEqual(match.score, [3, 2])

        var plain = Match(length: 5, skunksCount: false, pegs: [10, 100], dealer: .south)
        plain.resign(.south)
        XCTAssertEqual(plain.score, [0, 1])
    }

    /// Plays a whole match between two bots and returns it.
    func playMatch(_ bots: [Bot], length: Int = 1, using rng: inout SeededGenerator) -> Match {
        var match = Match(length: length, skunksCount: true)
        match.cutForDeal(using: &rng)
        while match.winner == nil {
            switch match.phase {
            case .cut: XCTFail("cut twice")
            case .deal: match.deal(using: &rng)
            case .discard:
                for side in Side.allCases {
                    let chosen = bots[side.rawValue].chooseDiscard(match.hand(side), isDealer: match.dealer == side, using: &rng)
                    match.discard(side, chosen)
                }
            case .starter: match.cutStarter(using: &rng)
            case .play(let side):
                if match.mustGo(side) { match.go() } else { match.play(bots[side.rawValue].choosePlay(match.view(for: side), using: &rng)) }
            case .show:
                if match.counted == 0 { XCTAssertEqual(match.table.count, 8) }
                match.countNext()
            case .gameOver: match.startNextGame()
            }
            XCTAssertTrue(match.pegs.allSatisfy { (0...121).contains($0) })
        }
        return match
    }

    func testWholeMatchesFinish() {
        var rng = SeededGenerator(seed: 1)
        for level in Level.allCases {
            let match = playMatch([Bot(level: level), Bot(level: .casual)], length: 3, using: &rng)
            XCTAssertGreaterThanOrEqual(match.score.max()!, 3)
            for result in match.results { XCTAssertLessThan(result.loserScore, 121) }
        }
    }

    func testSavedMatchComesBackTheSame() throws {
        var rng = SeededGenerator(seed: 3)
        var match = Match(length: 3, skunksCount: true)
        match.cutForDeal(using: &rng)
        match.deal(using: &rng)
        for side in Side.allCases { match.discard(side, Array(match.hand(side).prefix(2))) }
        match.cutStarter(using: &rng)
        if case .play(let side) = match.phase { match.play(match.hand(side)[0]) }
        let restored = try JSONDecoder().decode(Match.self, from: JSONEncoder().encode(match))
        XCTAssertEqual(restored.phase, match.phase)
        XCTAssertEqual(restored.table, match.table)
        XCTAssertEqual(restored.hand(.south), match.hand(.south))
        XCTAssertEqual(restored.crib, match.crib)
        XCTAssertEqual(restored.starter, match.starter)
    }

    // MARK: The bot

    func testDiscardKeepsTheObviousHand() {
        var rng = SeededGenerator(seed: 5)
        let bot = Bot(level: .intermediate)
        XCTAssertEqual(Set(bot.chooseDiscard(["5H", "5S", "5D", "JC", "2D", "KS"], isDealer: false, using: &rng)), ["2D", "KS"])
        // Not the dealer: a pair of fives is far too good to give away.
        let thrown = bot.chooseDiscard(["5H", "5S", "9D", "KC", "2D", "7S"], isDealer: false, using: &rng)
        XCTAssertLessThan(thrown.filter { $0.rank == 5 }.count, 2)
    }

    func testCribEstimate() {
        // Six cards with no fives leave all four in the pack; a pair of fives in the crib is worth far more than K-9.
        let options = Bot.discardOptions(["5H", "5S", "9D", "KC", "2D", "7S"])
        let fives = options.first { Set($0.discard) == ["5H", "5S"] }!
        let wide = options.first { Set($0.discard) == ["9D", "KC"] }!
        XCTAssertGreaterThan(fives.crib, 7)
        XCTAssertLessThan(wide.crib, 4.5)
        XCTAssertGreaterThan(wide.crib, 2)
    }

    func testBotOnlySeesItsOwnCards() {
        var rng = SeededGenerator(seed: 11)
        var match = Match(length: 1, skunksCount: false)
        match.cutForDeal(using: &rng)
        match.deal(using: &rng)
        for side in Side.allCases { match.discard(side, Array(match.hand(side).prefix(2))) }
        match.cutStarter(using: &rng)
        let view = match.view(for: .south)
        XCTAssertEqual(view.unseen.count, 52 - 6 - 1)
        XCTAssertTrue(match.hand(.north).allSatisfy(view.unseen.contains))
        XCTAssertTrue(view.simulation(opponentHand: []).hand(.north).isEmpty)
        XCTAssertTrue(view.simulation(opponentHand: []).crib.isEmpty)
    }

    func testStrongerLevelsWinMore() {
        var rng = SeededGenerator(seed: 2)
        func wins(_ a: Level, over b: Level, games: Int) -> Int {
            var won = 0
            for game in 0..<games {
                // Swap seats each game so neither side is favoured by the cut.
                let seats = game.isMultiple(of: 2) ? [a, b] : [b, a]
                let match = playMatch(seats.map(Bot.init(level:)), using: &rng)
                if seats[match.winner!.rawValue] == a { won += 1 }
            }
            return won
        }
        XCTAssertGreaterThan(wins(.intermediate, over: .beginner, games: 200), 125)
        XCTAssertGreaterThan(wins(.expert, over: .casual, games: 100), 52)
    }
}
