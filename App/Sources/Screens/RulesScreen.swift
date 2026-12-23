import CribbageCore
import SwiftUI

/// How to play, for someone who never has: the course of a hand and what scores, shown with cards.
struct RulesScreen: View {
    /// Shown unasked before a first match, rather than opened from a menu.
    var firstTime = false

    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings

    /// A hand worth working through: it has fifteens, a pair and runs in it at once.
    private static let workedHand: [Card] = ["7S", "8D", "8C", "9H"]
    private static let workedStarter: Card = "6S"

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    if firstTime {
                        Text("New to cribbage? Here is the whole game in a couple of minutes. You can find this page again in the menu.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    aim
                    hand
                    play
                    show
                    worked
                    winning
                    app
                    if firstTime {
                        Button("Start Playing", systemImage: "play.fill") { dismiss() }
                            .buttonStyle(ControlButtonStyle(accent: settings.theme.accent, wide: true))
                            .environment(\.isProminent, true)
                            .frame(maxWidth: 340)
                            .padding(.top, 6)
                    }
                }
                .frame(maxWidth: 560)
                .padding(16)
                .frame(maxWidth: .infinity)
            }
            // `-demoHelpScroll 0.5` opens the page halfway down, for screenshots.
            .defaultScrollAnchor(UnitPoint(x: 0.5, y: UserDefaults.standard.double(forKey: "demoHelpScroll")))
            .background(LinearGradient(colors: settings.theme.backdrop, startPoint: .top, endPoint: .bottom).ignoresSafeArea())
            .navigationTitle("How to Play")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(firstTime ? String(localized: "Skip") : String(localized: "Done")) { dismiss() }.accessibilityIdentifier("help-done")
                }
            }
        }
        // A full page on an iPad, where the default sheet is a small box in the middle of the screen.
        .presentationSizing(.page)
        .preferredColorScheme(.dark)
        .tint(settings.theme.accent)
    }

    // MARK: Sections

    private var aim: some View {
        Panel("The aim") {
            Prose("Be the first to move your peg 121 holes: up the board, back down, and up the middle to the finish. Every point you score moves your peg one hole. The game ends the moment someone gets there.")
            let width: CGFloat = 300
            PegboardView(holes: [[29, 17], [24, 12]])
                .frame(width: width, height: PegboardLayout.thickness(forLength: width))
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)
        }
    }

    private var hand: some View {
        Panel("A hand, step by step") {
            Step(1, "The deal", "You each get six cards.")
            Step(2, "The crib", "You each lay two cards away, face down. Those four make the crib: an extra hand that the dealer scores at the end. Give your own crib good cards, and your opponent's bad ones.")
            Step(3, "The starter", "A card is turned up from the pack. It counts as a fifth card in every hand at the end. If it is a jack, the dealer pegs 2.")
            Step(4, "The play", "You take turns laying cards, scoring as you go.")
            Step(5, "The show", "Each hand is counted, then the crib. The deal changes sides and the next hand begins.")
        }
    }

    private var play: some View {
        Panel("The play") {
            Prose("The non-dealer leads. Each card adds its value to a running count: aces are 1, court cards 10, the rest their number. The count may never pass 31.")
            Running(cards: ["8S", "7D", "9C", "7H"], notes: ["", "+2", "+3", "+2"])
            Prose("Here the 7 makes fifteen, the 9 completes a run of 7-8-9, and the last 7 makes thirty-one.")
            Points(rows: [
                (String(localized: "Making the count 15"), "2"),
                (String(localized: "Making the count 31"), "2"),
                (String(localized: "Matching the card before (a pair)"), "2"),
                (String(localized: "Three in a row of one rank"), "6"),
                (String(localized: "Four in a row of one rank"), "12"),
                (String(localized: "Completing a run of 3 or more, in any order"), String(localized: "1 a card")),
                (String(localized: "Playing the last card before 31"), "1"),
            ])
            Prose("If none of your cards fits under 31 you say \"go\". Your opponent plays on alone while they can and pegs 1 for the last card. Then the count starts again from nothing, until every card is played.")
        }
    }

    private var show: some View {
        Panel("The show") {
            Prose("After the play you pick your four cards up again and count them together with the starter. The non-dealer counts first, then the dealer, then the dealer's crib. Each card can be used in as many combinations as it fits.")
            Example(cards: ["7S", "8D"], title: "Fifteen", text: "Any cards adding up to 15.", points: "2")
            Example(cards: ["5H", "KC"], title: "Fifteen", text: "Court cards count 10.", points: "2")
            Example(cards: ["9S", "9H"], title: "Pair", text: "Three of a kind is 6, four is 12.", points: "2")
            Example(cards: ["3C", "4D", "5S"], title: "Run", text: "Three or more in order, any suits. One point a card.", points: "3")
            Example(cards: ["2H", "6H", "9H", "QH"], title: "Flush", text: "All four cards in your hand of one suit. 5 if the starter matches too.", points: "4")
            Example(cards: ["JS"], starter: "4S", title: "Nobs", text: "The jack of the starter's suit.", points: "1")
        }
    }

    private var worked: some View {
        let score = Scoring.score(hand: Self.workedHand, starter: Self.workedStarter, isCrib: false)
        return Panel("A hand counted") {
            HStack(spacing: 4) {
                ForEach(Self.workedHand) { CardView(card: $0, size: Example.card, back: settings.theme.cardBack) }
                CardView(card: Self.workedStarter, size: Example.card, back: settings.theme.cardBack, ring: settings.theme.accent)
                    .padding(.leading, 8)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement()
            .accessibilityLabel("Seven, eight, eight, nine, with a six turned up")
            Prose("The ringed card is the starter. 7 + 8 makes fifteen twice, once with each 8, and 6 + 9 makes a third. The 8s are a pair. And 6-7-8-9 is a run of four, twice over.")
            Points(rows: ShowCard.lines(score.items).map { ($0.text, "\($0.points)") } + [(String(localized: "Total"), "\(score.points)")], totalLast: true)
            Prose("You never have to do this sum yourself: the app counts every hand and shows you what it made. If you would rather count your own, choose that when you start a match. With muggins, the computer takes any points you miss.")
        }
    }

    private var winning: some View {
        Panel("Winning") {
            Prose("The first to 121 wins, even in the middle of the play or the show. If the loser has not passed hole 90 it is a skunk and counts as two games; if not even past hole 60 it is a double skunk and counts as three. The white lines on the board mark both. The loser deals first in the next game.")
        }
    }

    private var app: some View {
        Panel("In this app") {
            Tip("hand.tap", "Tap two cards, then the crib button on the table, to lay them away.")
            Tip("rectangle.portrait.on.rectangle.portrait", "In the play, tap a card to play it. Cards that would pass 31 are dimmed.")
            Tip("hand.raised", "When nothing fits, a Go button appears on the table.")
            Tip("lightbulb", "The lightbulb suggests a discard or a card to play.")
            Tip("line.3.horizontal", "The menu has the settings, this page, and the way out.")
        }
    }
}

// MARK: Pieces

/// A titled box holding one topic.
private struct Panel<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let content: Content

    init(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.title3.weight(.bold)).accessibilityAddTraits(.isHeader)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(.white.opacity(0.07), in: .rect(cornerRadius: 16))
    }
}

private struct Prose: View {
    let text: LocalizedStringKey
    init(_ text: LocalizedStringKey) { self.text = text }

    var body: some View {
        Text(text).font(.subheadline).foregroundStyle(.white.opacity(0.8)).fixedSize(horizontal: false, vertical: true)
    }
}

/// One numbered stage of a hand.
private struct Step: View {
    let number: Int, title: LocalizedStringKey, text: LocalizedStringKey
    @Environment(AppSettings.self) private var settings

    init(_ number: Int, _ title: LocalizedStringKey, _ text: LocalizedStringKey) {
        self.number = number; self.title = title; self.text = text
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("\(number)")
                .font(.footnote.weight(.bold))
                .foregroundStyle(.black)
                .frame(width: 22, height: 22)
                .background(settings.theme.accent, in: .circle)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold))
                Prose(text)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Cards that score together, with what they are called and worth.
private struct Example: View {
    static let card = CGSize(width: 38, height: 53)

    let cards: [Card]
    var starter: Card?
    let title: LocalizedStringKey, text: LocalizedStringKey, points: String
    @Environment(AppSettings.self) private var settings

    /// The cards read out, with the starter named as such.
    private var spoken: String {
        let names = cards.map(\.localizedSpokenName).joined(separator: ", ")
        guard let starter else { return names }
        let turned = starter.localizedSpokenName
        return names + ", " + String(localized: "with the \(turned) turned up")
    }

    var body: some View {
        HStack(spacing: 12) {
            HStack(spacing: -Self.card.width * 0.45) {
                ForEach(cards) { CardView(card: $0, size: Self.card, back: settings.theme.cardBack) }
                if let starter {
                    CardView(card: starter, size: Self.card, back: settings.theme.cardBack, ring: settings.theme.accent)
                        .padding(.leading, Self.card.width * 0.45 + 6)
                }
            }
            .frame(width: Self.card.width * 2.7, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(text).font(.footnote).foregroundStyle(.white.opacity(0.7)).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)
            Text(points)
                .font(.headline.monospacedDigit())
                .foregroundStyle(settings.theme.accent)
        }
        .accessibilityElement()
        .accessibilityLabel(Text(title) + Text(verbatim: ", \(points). \(spoken). ") + Text(text))
    }
}

/// Cards as they are played one after another, with the count under each and what it pegged.
private struct Running: View {
    let cards: [Card]
    let notes: [String]
    @Environment(AppSettings.self) private var settings

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ForEach(Array(cards.enumerated()), id: \.offset) { index, card in
                VStack(spacing: 4) {
                    CardView(card: card, size: Example.card, back: settings.theme.cardBack)
                    Text("\(cards.prefix(index + 1).reduce(0) { $0 + $1.value })")
                        .font(.subheadline.weight(.semibold).monospacedDigit())
                    Text(notes[index].isEmpty ? " " : notes[index])
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(settings.theme.accent)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement()
        .accessibilityLabel("Eight, then seven for fifteen and 2 points, then nine for twenty-four and a run worth 3, then seven for thirty-one and 2 points")
    }
}

/// A small table of what things are worth.
private struct Points: View {
    let rows: [(String, String)]
    var totalLast = false
    @Environment(AppSettings.self) private var settings

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                let total = totalLast && index == rows.count - 1
                HStack {
                    Text(row.0).font(total ? .subheadline.weight(.bold) : .subheadline)
                    Spacer(minLength: 8)
                    Text(row.1).font(.subheadline.weight(.semibold).monospacedDigit()).foregroundStyle(settings.theme.accent)
                }
                .padding(.vertical, 7)
                .accessibilityElement(children: .combine)
                if index < rows.count - 1 { Divider().overlay(.white.opacity(0.12)) }
            }
        }
        .padding(.horizontal, 12)
        .background(.black.opacity(0.22), in: .rect(cornerRadius: 10))
    }
}

/// One thing to know about the controls.
private struct Tip: View {
    let symbol: String, text: LocalizedStringKey
    @Environment(AppSettings.self) private var settings

    init(_ symbol: String, _ text: LocalizedStringKey) {
        self.symbol = symbol; self.text = text
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: symbol).foregroundStyle(settings.theme.accent).frame(width: 24)
            Prose(text)
        }
        .accessibilityElement(children: .combine)
    }
}
