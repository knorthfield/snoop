# Snoop

A macOS app for WHOOP bands (4.0, 5.0 and MG). It connects to the band over Bluetooth, keeps all
data in a database on your Mac, and calculates sleep, recovery and strain there. There is no
account, no cloud and no subscription.

Snoop does what the band does and not more: sleep, recovery, strain, workouts, live heart rate,
steps, health values, the wake alarm and trends. One addition: you can use the band's vibration
in your own automations, through Shortcuts.

> Snoop is not affiliated with WHOOP. It is not a medical device, and its values are estimates.
> See [ATTRIBUTION.md](ATTRIBUTION.md).

## Shortcuts

| Action | What it does |
| --- | --- |
| Vibrate Band | Makes the band vibrate, 1 to 8 pulses. |
| Stop Band Vibration | Stops a vibration. |
| Get Band Metric | Gives recovery, sleep, strain, heart rate, heart rate variability, resting heart rate, battery or "is worn" as a number, for an If action. |

In Settings > Band you can select a Shortcut that runs when you double-tap the band.

Snoop must be open for these to work. It stays in the menu bar when you close the window.

## Limits

- Blood oxygen comes only from an imported WHOOP export. The band's Bluetooth data has no
  confirmed blood oxygen value.
- Skin temperature is for WHOOP 5.0 and MG only.
- Sleep stages are an estimate from movement and heart rate.
- The wake alarm on WHOOP 5.0 and MG is not fully confirmed. Do not use it as your only alarm.
- The band connects to one device at a time. Close the WHOOP app on your phone when you use Snoop.

## Build

You need Xcode 27 and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
xcodegen generate
xcodebuild -scheme Snoop -destination 'platform=macOS,arch=arm64' build
```

`project.yml` is the source of the Xcode project. Do not edit `Snoop.xcodeproj`.

## Test

```sh
swift test --package-path Packages/BandKit
xcodebuild -scheme Snoop -destination 'platform=macOS,arch=arm64' test
```

A debug build has a Debug menu with "Load Sample Data", to see the screens without a band.

## Layout

| Path | Contents |
| --- | --- |
| `Packages/BandKit/Sources/WhoopProtocol` | Frames, checksums, commands and record decoders. No Bluetooth code. |
| `Packages/BandKit/Sources/Scoring` | Sleep, heart rate variability, recovery, strain, energy and workouts from samples. |
| `Snoop/Band` | The Bluetooth connection and the history sync. |
| `Snoop/Store` | The SQLite database (GRDB) and the daily calculation. |
| `Snoop/Screens` | The window, the menu bar item and Settings. |
| `Snoop/Intents` | The Shortcuts actions and the double-tap action. |
| `Snoop/Import` | The WHOOP export importer. |

The database is `~/Library/Application Support/Snoop/Snoop.sqlite`.

## Licence

MIT. See [LICENSE](LICENSE) and [ATTRIBUTION.md](ATTRIBUTION.md).
