# Releasing Cribbage

App Store name *Muggins Cribbage*, bundle ID `com.patlaplante.Cribbage`. Personal settings (`TEAM_ID`, `ASC_KEY_ID`, `ASC_ISSUER_ID`) come from
`~/.config/mac-app-kit/defaults.env` or `./.release.env` (git-ignored). The API key is read from
`~/.appstoreconnect/private_keys/AuthKey_<id>.p8`.

## One-time setup

1. App Store Connect → Apps → + → New App: platform iOS, bundle ID `com.patlaplante.Cribbage`, and a name nobody
   else is using ("Cribbage" on its own is taken). The App Store Connect API cannot create the app record.
2. App Privacy → Get Started → "Data Not Collected" → **Publish**. This has no public API either.

## Each release

```sh
# bump MARKETING_VERSION and CURRENT_PROJECT_VERSION in App/project.yml, then:
Tools/release.sh              # archive, export and upload the build to App Store Connect
Tools/asc.py all              # listing text (Marketing/listing.json), screenshots, price, review contact, build
Tools/asc.py submit           # send it to App Review
```

`Tools/release.sh --no-upload` stops after exporting `build/Cribbage.ipa`.

## Screenshots

```sh
Tools/screenshots.sh          # builds for the simulator and writes Marketing/screenshot-*.png
```

It launches the prepared positions (`-demo discard` and so on) on an iPhone Pro Max simulator, which gives the
6.9-inch size App Store Connect asks for. `Tools/screenshots.sh --duo` does the same on the outside of a folded
iPhone Duo, writing `Marketing/duo-*.png`; upload them with `Tools/asc.py screenshots --duo`.
`Tools/screenshots.sh --ipad` takes the 13-inch iPad set, `Marketing/ipad-*.png`, uploaded with
`Tools/asc.py screenshots --ipad`. An update to an app already on sale starts with `Tools/asc.py version 1.2`.

## Folding iPhone

A script cannot open a simulator's hinge. To see the inner screen's layouts, draw the app in a box of its size on any
simulator, with a pretend crease for the half-open ones:

```sh
xcrun simctl launch booted com.patlaplante.Cribbage -demo discard -demoFrame 669x951                    # open, upright
xcrun simctl launch booted com.patlaplante.Cribbage -demo discard -demoFrame 951x669                    # open, sideways
xcrun simctl launch booted com.patlaplante.Cribbage -demo discard -demoFrame 669x951 -demoFold across   # half open
xcrun simctl launch booted com.patlaplante.Cribbage -demo discard -demoFrame 951x669 -demoFold down
```

## Languages

English, Canadian English, French, Canadian French and Spanish. Every string is in `App/Sources/Localizable.xcstrings`,
which Xcode opens as a table. Canadian French is a full copy of the French with its own wording where it differs (a
run is a *séquence*); Canadian English only holds the strings that differ from the English in the code.

A string added to the code needs adding there in each language, or it shows in English. Opening the project in Xcode
and building adds new strings to the table and marks the ones without a translation. To see a language:

```sh
xcrun simctl launch booted com.patlaplante.Cribbage -AppleLanguages "(fr-CA)" -AppleLocale fr_CA
```

## Icon

```sh
swift run MakeIcon App/Assets.xcassets/AppIcon.appiconset/AppIcon.png
```
