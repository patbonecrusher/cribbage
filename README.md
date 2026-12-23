# Cribbage

A native cribbage game for iPhone and iPad ([*Muggins Cribbage* on the App Store](https://apps.apple.com/app/id6843870486)): play matches against a computer opponent with five levels, on a card table and
pegboard that work in portrait and landscape. Built the same way as its sibling, Backgammon.

No ads, no in-app purchases, no account, no tracking and no network access.
Swift and SwiftUI, no third-party code. MIT licensed.

## Features

- **Six-card cribbage for two**, every game to 121: the discard to the crib, the play to thirty-one with go and
  last card, his heels and his nobs, and the show.
- **Match play.** Play to 1, 2, 3, 5 or 7 games. With skunks on, a skunk counts as two games and a double skunk as
  three. The loser of a game deals the next.
- **Every hand counted for you**, itemised: fifteens, pairs, runs, flushes and nobs.
- **Five levels.** Beginner and Casual make mistakes on purpose. Intermediate works out the expected value of every
  discard exactly and takes every peg on offer. Advanced also weighs what each card it plays leaves for you, and
  Expert plays the rest of the hand out against many possible hands before each card.
- **An honest opponent.** Both sides are dealt from one pack shuffled with the system random number generator, and
  the bot is only ever handed its own cards and what is face up on the table. The Statistics screen shows what the
  cards have given each side.
- **A pegboard** with two pegs a side that leapfrog as you score, and the skunk lines marked.
- **Four table themes**, either peg colour, synthesised sound, haptics, and a hint when you want one.
- **The match is saved** after every card and picked up again when the app reopens.
- **VoiceOver** reads every card, the count and the scores.
- **In English, French and Spanish**, with Canadian English and Canadian French variants.

## Build

Needs Xcode 16 or later and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```sh
App/generate.sh                 # writes App/Local.xcconfig (signing team, git-ignored) and the .xcodeproj
open App/Cribbage.xcodeproj     # choose a simulator or your iPhone and Run
swift test                      # scoring, match and bot tests, on the Mac
xcodebuild -project App/Cribbage.xcodeproj -scheme Cribbage \
    -destination 'platform=iOS Simulator,name=iPhone 17 Pro' test   # plays a hand by touch in the simulator
```

Run `App/generate.sh` again after adding or removing source files.

## Layout

| Path | Purpose |
| --- | --- |
| `Sources/CribbageCore/` | Platform-neutral core: cards, scoring, the match and the bot |
| `App/` | The app: `project.yml`, `Sources/` (game model, table and pegboard views, screens), assets |
| `Tests/CribbageCoreTests/` | Unit tests (`swift test`) |
| `App/UITests/` | A UI test that lays away, plays a hand out and sits through the show |
| `Tools/MakeIcon` | Draws the app icon: `swift run MakeIcon App/Assets.xcassets/AppIcon.appiconset/AppIcon.png` |
| `Tools/screenshots.sh` | Takes screenshots of the prepared positions into `Marketing/` |

## How the bot chooses

- **The discard.** For each of the fifteen ways to lay away two cards it averages what the four kept cards score
  over all 46 possible starters, and what the crib scores with those two cards, two unseen cards and a starter. The
  crib counts for the dealer and against the other side. The easy levels add random error to each estimate.
- **The play.** The lower levels take whatever pegs most now. Advanced subtracts what each card is likely to give
  away to the reply. Expert deals the opponent 48 possible hands from the cards it has not seen and plays the rest
  of the hand out for each candidate, with pegging out (or being pegged out on) outweighing everything else.

## Launch arguments

For screenshots and testing:

- `-demo discard`, `-demo pegging` or `-demo show` opens the same prepared deal at three moments.
- `-demoSelect YES` picks two cards for the crib in the `discard` demo.
- `-demoFrozen YES` removes the pauses between moves.
- `-demoLandscape YES` turns the screen sideways.
- `-demoAutoplay YES` lets the computer play both sides of a new match.
- `-demoFold across` or `-demoFold down` pretends to be a folding iPhone held half open.
- Any setting can be given the same way, for example `-theme midnight -matchLength 3 -level 4`.

## Licence

MIT. See [LICENSE](LICENSE).
