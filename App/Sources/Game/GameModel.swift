import CribbageCore
import Observation
import SwiftUI

/// A match against the computer as the screen shows it: the rules state plus cards, pegs, selection and timing.
/// The player is always `Side.south`; the computer is `Side.north`.
@MainActor @Observable
final class GameModel {
    nonisolated static let player = Side.south
    nonisolated static let computer = Side.north

    /// Something the player has asked to do, carried out by the game loop.
    private enum Move: Equatable {
        case discard([Card])
        case card(Card)
        case go
        case claim(Int)
    }

    /// Cards the player has been asked to count.
    struct Claim: Equatable {
        var cards: [Card]
        var starter: Card
        var isCrib: Bool
    }

    private(set) var match: Match
    let level: Level
    /// Who counts the player's hands. Chosen when the match starts.
    let counting: Counting

    private(set) var cards: [ShownCard]
    /// The holes each side's two pegs are in. 0 and -1 are the starting holes; the higher peg is the score.
    private(set) var pegHoles: [[Int]]
    /// The cards picked out for the crib, in the order they were tapped.
    private(set) var selection: [Card] = []
    private(set) var message: String?
    private(set) var hint: String?
    private(set) var computerThinking = false
    /// The hand or crib that has just been counted, while its score is on screen.
    private(set) var showing: Counted?
    /// The player's hand or crib, while it waits for them to say what it is worth.
    private(set) var claiming: Claim?
    /// True once the result of a finished game should be on screen.
    private(set) var showingResult = false
    /// Counters that tick when a card moves or a peg does. The screen plays a haptic for each.
    private(set) var cardCount = 0
    private(set) var pegCount = 0

    private var pending: Move?
    private var isDealing = false
    private var recordedGames: Int
    private var task: Task<Void, Never>?
    private var rng = SystemRandomNumberGenerator()
    private let bot: Bot
    private let settings: AppSettings
    private let stats: StatsStore
    private let sounds: SoundPlayer
    /// Multiplies every pause. Zero in UI tests and screenshots.
    var pace = 1.0
    /// Lets the computer play the player's side too, to test whole matches without touching the screen.
    var autoplay = false

    convenience init(length: Int, skunksCount: Bool, level: Level, counting: Counting = .automatic, settings: AppSettings, stats: StatsStore, sounds: SoundPlayer) {
        self.init(match: Match(length: length, skunksCount: skunksCount), level: level, counting: counting, recordedGames: 0, settings: settings, stats: stats, sounds: sounds)
    }

    /// A match picked up where it stands: a saved one, or a prepared position.
    init(match: Match, level: Level, counting: Counting = .automatic, recordedGames: Int, settings: AppSettings, stats: StatsStore, sounds: SoundPlayer) {
        self.match = match
        self.level = level
        self.counting = counting
        bot = Bot(level: level)
        self.recordedGames = recordedGames
        self.settings = settings; self.stats = stats; self.sounds = sounds
        cards = ShownCard.layout(for: match)
        pegHoles = Side.allCases.map { match.pegs($0) > 0 ? [match.pegs($0), 0] : [0, -1] }
        showingResult = match.phase == .gameOver
    }

    // MARK: What the screen asks

    /// True while the player is choosing two cards for the crib.
    var playerDiscarding: Bool { match.phase == .discard && !match.hasDiscarded(Self.player) && pending == nil && !isDealing && !autoplay }
    var canDiscard: Bool { playerDiscarding && selection.count == 2 }
    /// True while it is the player's turn in the play.
    var playerToPlay: Bool { match.phase == .play(Self.player) && pending == nil && showing == nil && !autoplay }
    var mustGo: Bool { playerToPlay && match.mustGo(Self.player) }
    /// The cards the player may play now.
    var playable: Set<Card> { playerToPlay ? Set(match.playable(Self.player)) : [] }
    var canResign: Bool { match.phase != .gameOver && match.phase != .cut }
    var canHint: Bool { (playerDiscarding || playerToPlay) && hint == nil }
    /// True while cards are being played to the table, so the count should be on show.
    var countVisible: Bool {
        if case .play = match.phase { return true }
        return false
    }

    /// How many games resigning now would give away.
    var resignationCost: Int { match.resignationKind(Self.player).rawValue }

    // MARK: What the player does

    /// Starts or continues the game: the computer plays until the player has something to do.
    func resume() {
        task?.cancel()
        // A cancelled run never gets to take its own message down.
        if message != nil { say(nil) }
        // If it was interrupted halfway through a deal or a move, put the cards and pegs where the rules say they are.
        let expected = ShownCard.layout(for: match)
        if cards != expected { cards = expected }
        isDealing = false
        syncPegs()
        task = Task { [weak self] in try? await self?.run() }
    }

    func stop() {
        task?.cancel()
        save()
    }

    /// A tap on one of the player's cards: picks it for the crib, or plays it.
    func tap(_ card: Card) {
        if playerDiscarding {
            hint = nil
            if let index = selection.firstIndex(of: card) {
                selection.remove(at: index)
            } else {
                // A third card takes the place of the first one picked.
                if selection.count == 2 { selection.removeFirst() }
                selection.append(card)
            }
            cardCount += 1
        } else if playerToPlay, match.hand(Self.player).contains(card), match.canPlay(card) {
            act(.card(card))
        }
    }

    /// Sends the two selected cards to the crib.
    func discard() {
        guard canDiscard else { return }
        act(.discard(selection))
    }

    func go() {
        guard mustGo else { return }
        act(.go)
    }

    /// Moves on from the score of a counted hand.
    func continueShow() {
        guard showing != nil else { return }
        withAnimation(.smooth(duration: 0.2)) { showing = nil }
        resume()
    }

    /// Says what the hand or crib being counted is worth.
    func claim(_ points: Int) {
        guard claiming != nil else { return }
        withAnimation(.smooth(duration: 0.2)) { claiming = nil }
        act(.claim(points))
    }

    func resign() {
        guard canResign else { return }
        task?.cancel()
        pending = nil
        selection = []
        showing = nil
        claiming = nil
        computerThinking = false
        match.resign(Self.player)
        save()
        resume()
    }

    func nextGame() {
        guard match.phase == .gameOver, match.winner == nil else { return }
        match.startNextGame()
        showingResult = false
        save()
        resume()
    }

    func showHint() {
        guard canHint else { return }
        let bot = Bot(level: .expert)
        if playerDiscarding {
            let hand = match.hand(Self.player), isDealer = match.dealer == Self.player
            Task {
                let thrown = await Task.detached { var rng = SystemRandomNumberGenerator(); return bot.chooseDiscard(hand, isDealer: isDealer, using: &rng) }.value
                guard playerDiscarding, match.hand(Self.player) == hand else { return }
                hint = String(localized: "Lay away \(thrown[0].name) and \(thrown[1].name)")
            }
        } else if mustGo {
            hint = String(localized: "Say go")
        } else {
            let view = match.view(for: Self.player), played = match.table.count
            Task {
                let card = await Task.detached { var rng = SystemRandomNumberGenerator(); return bot.choosePlay(view, using: &rng) }.value
                guard playerToPlay, match.table.count == played else { return }
                hint = String(localized: "Play the \(card.name)")
            }
        }
    }

    /// Picks cards for the crib as soon as the hand is dealt. For screenshots.
    func selectForDemo(_ cards: [Card]) {
        Task {
            for _ in 0..<40 where !playerDiscarding { try? await Task.sleep(for: .seconds(0.1)) }
            for card in cards { tap(card) }
        }
    }

    private func act(_ move: Move) {
        hint = nil
        selection = []
        pending = move
        resume()
    }

    // MARK: Running the game

    private func run() async throws {
        while true {
            try Task.checkCancellation()
            if showing != nil {
                // The score of a counted hand stays up until the player has read it.
                guard autoplay || settings.autoCount else { return }
                try await pause(autoplay ? 0.8 : 3.0)
                withAnimation(.smooth(duration: 0.2)) { showing = nil }
            }

            switch match.phase {
            case .cut:
                try await pause(0.5)
                let cut = match.cutForDeal(using: &rng)
                save()
                cards = [ShownCard(card: cut.south, place: .deck, faceUp: false), ShownCard(card: cut.north, place: .deck, faceUp: false)]
                try await pause(0.2)
                withAnimation(.snappy(duration: 0.35)) {
                    cards = [ShownCard(card: cut.south, place: .hand(Self.player)), ShownCard(card: cut.north, place: .hand(Self.computer))]
                }
                sounds.play(.card)
                cardCount += 1
                say(match.dealer == Self.player ? String(localized: "You cut the lower card: your deal") : String(localized: "Computer cut the lower card and deals"))
                try await pause(1.9)
                say(nil)

            case .deal:
                try await gatherCards()
                match.deal(using: &rng)
                save()
                try await dealOut()

            case .discard:
                if !match.hasDiscarded(Self.computer) {
                    computerThinking = true
                    let bot = bot, hand = match.hand(Self.computer), isDealer = match.dealer == Self.computer
                    async let thinking = Task.detached { var rng = SystemRandomNumberGenerator(); return bot.chooseDiscard(hand, isDealer: isDealer, using: &rng) }.value
                    try await pause(0.9)
                    let thrown = await thinking
                    try Task.checkCancellation()
                    match.discard(Self.computer, thrown)
                    computerThinking = false
                    cardMoved()
                    continue
                }
                var thrown: [Card]
                if autoplay {
                    thrown = bot.chooseDiscard(match.hand(Self.player), isDealer: match.dealer == Self.player, using: &rng)
                    try await pause(0.3)
                } else {
                    guard case .discard(let chosen)? = pending else { return }
                    thrown = chosen
                }
                pending = nil
                match.discard(Self.player, thrown)
                cardMoved()

            case .starter:
                try await pause(0.6)
                let award = match.cutStarter(using: &rng)
                record(award)
                cardMoved()
                try await announce(award)
                if award == nil { try await pause(0.3) }

            case .play(let side):
                let byHand = side == Self.player && !autoplay
                var card: Card?
                if byHand {
                    computerThinking = false
                    switch pending {
                    case .card(let chosen)?: card = chosen
                    case .go?: card = nil
                    default: return
                    }
                    pending = nil
                } else {
                    computerThinking = side == Self.computer
                    if !match.mustGo(side) {
                        let bot = bot, view = match.view(for: side)
                        async let thinking = Task.detached { var rng = SystemRandomNumberGenerator(); return bot.choosePlay(view, using: &rng) }.value
                        try await pause(0.75)
                        card = await thinking
                    } else {
                        try await pause(0.75)
                    }
                    try Task.checkCancellation()
                    computerThinking = false
                }

                if let card {
                    let award = match.play(card)
                    record(award)
                    if match.phase == .show {
                        // The hands are about to be picked up for the show; let the last card be seen on the table first.
                        save()
                        withAnimation(.snappy(duration: 0.3)) { place(card, on: side) }
                        sounds.play(.card)
                        cardCount += 1
                    } else {
                        cardMoved()
                    }
                    try await announce(award)
                    if award == nil { try await pause(byHand ? 0.15 : 0.3) }
                    if match.phase == .show {
                        try await pause(0.5)
                        withAnimation(.smooth(duration: 0.45)) { cards = ShownCard.layout(for: match) }
                    }
                } else {
                    let award = match.go()
                    record(award)
                    save()
                    sounds.play(.knock)
                    say(side == Self.player ? String(localized: "You say go") : String(localized: "Computer says go"))
                    try await pause(0.9)
                    say(nil)
                    if award != nil { withAnimation(.snappy(duration: 0.3)) { cards = ShownCard.layout(for: match) } }
                    try await announce(award)
                }

            case .show:
                let next = match.nextToCount
                var claim: Int?
                if counting != .automatic, next.side == Self.player, !autoplay {
                    // The player counts these cards. Nothing is pegged until they have said what they make.
                    guard case .claim(let points)? = pending else {
                        if claiming == nil, let starter = match.starter {
                            try await pause(0.6)
                            let cards = next.isCrib ? match.crib : match.kept(next.side)
                            withAnimation(.smooth(duration: 0.25)) { claiming = Claim(cards: cards, starter: starter, isCrib: next.isCrib) }
                        }
                        return
                    }
                    pending = nil
                    claim = points
                } else {
                    try await pause(0.6)
                }
                var counted = counting == .muggins ? match.countNext(claiming: claim) : match.countNext()
                counted.claimed = claim
                if let claim { stats.addClaim(claim, worth: counted.score.points, muggins: counted.muggins) }
                stats.addCount(counted.score.points - counted.muggins, isCrib: counted.isCrib, player: counted.side == Self.player)
                save()
                // Turns the crib face up when it is the crib's turn.
                withAnimation(.snappy(duration: 0.4)) { cards = ShownCard.layout(for: match) }
                if counted.isCrib { sounds.play(.card) }
                withAnimation(.smooth(duration: 0.25)) { showing = counted }
                if counted.score.points > 0 {
                    try await pause(0.3)
                    syncPegs()
                    sounds.play(.peg)
                    pegCount += 1
                }

            case .gameOver:
                computerThinking = false
                recordResult()
                syncPegs()
                guard !showingResult else { return }
                try await pause(0.7)
                if let result = match.lastResult { sounds.play(result.winner == Self.player ? .win : .lose) }
                withAnimation(.smooth(duration: 0.4)) { showingResult = true }
                guard autoplay, match.winner == nil else { return }
                try await pause(2)
                nextGame()
                return
            }
        }
    }

    private func pause(_ seconds: Double) async throws {
        if pace > 0 { try await Task.sleep(for: .seconds(seconds * pace)) } else { try Task.checkCancellation() }
    }

    private func say(_ text: String?) {
        withAnimation(.smooth(duration: 0.25)) { message = text }
    }

    /// Saves and moves the cards on screen to where the match now has them.
    private func cardMoved() {
        save()
        withAnimation(.snappy(duration: 0.35)) { cards = ShownCard.layout(for: match) }
        sounds.play(.card)
        cardCount += 1
    }

    /// Puts a card that has just been played at the end of the row on the table.
    private func place(_ card: Card, on side: Side) {
        guard let index = cards.firstIndex(where: { $0.card == card }) else { return }
        let onTable = cards.filter { $0.place == .table }
        cards[index].place = .table
        cards[index].index = onTable.count
        cards[index].group = onTable.map(\.group).max() ?? 0
        cards[index].owner = side
        cards[index].faceUp = true
    }

    /// Statistics for points pegged in the play. Done at once, so nothing is lost if the game is interrupted.
    private func record(_ award: Award?) {
        guard let award else { return }
        stats.addPegging(award.points, player: award.side == Self.player)
    }

    /// Moves the peg and says what the points were for.
    private func announce(_ award: Award?) async throws {
        guard let award else { return }
        syncPegs()
        sounds.play(.peg)
        pegCount += 1
        // "Fifteen, pair": a capital on the first thing only.
        let list = award.items.map(\.localizedTitle).joined(separator: ", ")
        let what = String(list.prefix(1) + list.dropFirst().lowercased()), points = award.points
        say(award.side == Self.player ? String(localized: "You: \(what) for \(points)") : String(localized: "Computer: \(what) for \(points)"))
        try await pause(1.15)
        say(nil)
    }

    /// Makes the pegs on the board match the score: the back peg jumps over the front one.
    private func syncPegs() {
        for side in Side.allCases {
            let score = match.pegs(side)
            var holes = pegHoles[side.rawValue]
            if score == 0 {
                holes = [0, -1]
            } else if holes.max() != score {
                holes[holes[0] <= holes[1] ? 0 : 1] = score
            }
            if holes != pegHoles[side.rawValue] {
                withAnimation(.smooth(duration: 0.5)) { pegHoles[side.rawValue] = holes }
            }
        }
    }

    /// Slides the cards of the last hand back to the pack.
    private func gatherCards() async throws {
        guard !cards.isEmpty else { return }
        withAnimation(.smooth(duration: 0.35)) {
            for index in cards.indices {
                cards[index].place = .deck
                cards[index].faceUp = false
                cards[index].dimmed = false
            }
        }
        try await pause(0.45)
        cards = []
    }

    /// Deals the new hands out from the pack, one card at a time.
    private func dealOut() async throws {
        isDealing = true
        let dealt = ShownCard.layout(for: match)
        cards = dealt.map { var card = $0; card.place = .deck; card.faceUp = false; return card }
        sounds.play(.shuffle)
        try await pause(0.6)
        let first = match.hand(match.dealer.opponent), second = match.hand(match.dealer)
        for card in zip(first, second).flatMap({ [$0, $1] }) {
            guard let target = dealt.first(where: { $0.card == card }), let index = cards.firstIndex(where: { $0.card == card }) else { continue }
            withAnimation(.snappy(duration: 0.3)) { cards[index] = target }
            sounds.play(.card)
            cardCount += 1
            try await pause(0.1)
        }
        isDealing = false
    }

    private func recordResult() {
        guard match.results.count > recordedGames, let result = match.results.last else { return }
        recordedGames = match.results.count
        stats.addGame(result, level: level, playerWon: result.winner == Self.player, matchOver: match.winner != nil)
        save()
    }

    // MARK: Saving

    private struct Saved: Codable {
        var match: Match
        var level: Level
        var recordedGames: Int
        /// Missing from matches saved before there was a choice.
        var counting: Counting?
    }

    private static var saveURL: URL { URL.applicationSupportDirectory.appending(path: "match.json") }

    static var hasSavedMatch: Bool { FileManager.default.fileExists(atPath: saveURL.path) }

    private func save() {
        if match.winner != nil && recordedGames == match.results.count {
            try? FileManager.default.removeItem(at: Self.saveURL)
            return
        }
        guard let data = try? JSONEncoder().encode(Saved(match: match, level: level, recordedGames: recordedGames, counting: counting)) else { return }
        try? FileManager.default.createDirectory(at: URL.applicationSupportDirectory, withIntermediateDirectories: true)
        try? data.write(to: Self.saveURL, options: .atomic)
    }

    /// The match that was in progress when the app last closed, if any.
    static func restore(settings: AppSettings, stats: StatsStore, sounds: SoundPlayer) -> GameModel? {
        guard let data = try? Data(contentsOf: saveURL), let saved = try? JSONDecoder().decode(Saved.self, from: data) else { return nil }
        return GameModel(match: saved.match, level: saved.level, counting: saved.counting ?? .automatic, recordedGames: saved.recordedGames, settings: settings, stats: stats, sounds: sounds)
    }

    static func discardSavedMatch() {
        try? FileManager.default.removeItem(at: saveURL)
    }
}
