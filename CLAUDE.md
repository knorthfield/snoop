# Snoop

A macOS app for WHOOP bands. macOS 26, Apple silicon, Swift 6. See [README.md](README.md).

## Rules

- Core band features only. The one planned addition is the Shortcuts actions. Do not add other features.
- Standard macOS controls, system fonts, semantic colours, SF Symbols and Swift Charts. No custom components.
- `project.yml` is the source of the Xcode project. Run `xcodegen generate` after you change it.
- Do not copy source code from `../noop`. Its `docs/` folder is the protocol reference.
- Never add the band commands that erase data, write firmware or restart the band
  (25, 32, 36 to 38, 45, 99, 142 to 144).
- Acknowledge a history chunk to the band only after the chunk is in the database.
- No user data leaves the Mac.
- Bluetooth does not work in the development VM. Tests with a band run on the Mac.

## Build and test

```sh
xcodegen generate
swift test --package-path Packages/BandKit
xcodebuild -scheme Snoop -destination 'platform=macOS,arch=arm64' test
```
