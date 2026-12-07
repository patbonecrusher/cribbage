import CribbageCore
import Observation
import SwiftUI

/// Who counts the player's hands and cribs at the show.
enum Counting: String, Codable, CaseIterable, Identifiable {
    /// The app counts everything.
    case automatic
    /// The player says what their cards are worth, and pegs the right score whatever they said.
    case practice
    /// The player pegs only what they claim, and the computer takes what they miss.
    case muggins

    var id: String { rawValue }

    var name: String {
        switch self {
        case .automatic: String(localized: "The app counts")
        case .practice: String(localized: "I count my own")
        case .muggins: String(localized: "I count, with muggins")
        }
    }

    var blurb: String {
        switch self {
        case .automatic: String(localized: "Every hand is counted for you.")
        case .practice: String(localized: "You say what your hand and crib are worth. You always peg the right score, and see what you missed.")
        case .muggins: String(localized: "You peg only what you claim, and the computer takes any points you miss.")
        }
    }
}

/// The player's preferences, kept in UserDefaults.
@MainActor @Observable
final class AppSettings {
    var themeID: String { didSet { defaults.set(themeID, forKey: "theme") } }
    var soundOn: Bool { didSet { defaults.set(soundOn, forKey: "sound") } }
    var hapticsOn: Bool { didSet { defaults.set(hapticsOn, forKey: "haptics") } }
    /// Move on from each counted hand after a few seconds, without waiting for Continue.
    var autoCount: Bool { didSet { defaults.set(autoCount, forKey: "autoCount") } }
    /// Dim the cards that would take the count past thirty-one.
    var showPlayable: Bool { didSet { defaults.set(showPlayable, forKey: "showPlayable") } }
    /// Play the theme's second peg colour instead of the first.
    var swapPegs: Bool { didSet { defaults.set(swapPegs, forKey: "swapPegs") } }
    /// Whether the how-to-play page has been offered before a first match.
    var seenHowToPlay: Bool { didSet { defaults.set(seenHowToPlay, forKey: "seenHowToPlay") } }

    var level: Level { didSet { defaults.set(level.rawValue, forKey: "level") } }
    var matchLength: Int { didSet { defaults.set(matchLength, forKey: "matchLength") } }
    var skunksCount: Bool { didSet { defaults.set(skunksCount, forKey: "skunks") } }
    var counting: Counting { didSet { defaults.set(counting.rawValue, forKey: "counting") } }

    var theme: TableTheme { TableTheme.all.first { $0.id == themeID } ?? TableTheme.all[0] }

    /// A side's peg colours, centre to rim.
    func pegColors(_ side: Side) -> [Color] { (side == GameModel.player) != swapPegs ? theme.pegA : theme.pegB }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: ["theme": TableTheme.all[0].id, "sound": true, "haptics": true, "showPlayable": true,
                                     "level": Level.casual.rawValue, "matchLength": 3, "skunks": true])
        themeID = defaults.string(forKey: "theme") ?? TableTheme.all[0].id
        soundOn = defaults.bool(forKey: "sound")
        hapticsOn = defaults.bool(forKey: "haptics")
        autoCount = defaults.bool(forKey: "autoCount")
        showPlayable = defaults.bool(forKey: "showPlayable")
        swapPegs = defaults.bool(forKey: "swapPegs")
        seenHowToPlay = defaults.bool(forKey: "seenHowToPlay")
        level = Level(rawValue: defaults.integer(forKey: "level")) ?? .casual
        matchLength = defaults.integer(forKey: "matchLength")
        skunksCount = defaults.bool(forKey: "skunks")
        counting = Counting(rawValue: defaults.string(forKey: "counting") ?? "") ?? .automatic
    }
}
