# iWords
### See project website at [iWords.org ↗](https://iwords.org)

## About this fork

This repository is a fork of iWords, originally created as a macOS GUI for William Whitaker's WORDS Latin dictionary and parser. It preserves the original macOS app and adds an iOS app that performs dictionary lookups offline using a Swift port of the WORDS logic and bundled dictionary data. The macOS target and its existing workflow remain unchanged.

The upstream WORDS project is maintained [here](https://mk270.github.io/whitakers-words/). See [iOS/INTEGRATION_NOTES.md](iOS/INTEGRATION_NOTES.md) for details about the iOS implementation.

## Build

Open `iWords.xcodeproj` in Xcode. Select the `iWords (iOS)` scheme to build for an iOS 15 or later simulator/device, or select `iWords (macOS)` for the macOS app.

> [!NOTE]
> The original iWords macOS app is no longer under active development. This fork adds the iOS target; maintenance and future changes may differ from the original project. See [iWords.org](https://iwords.org) for information about the original app.

The original project was still in alpha when it entered maintenance mode, so some parts of the codebase may be unfinished. This project is distributed under the GNU GPL v3; see [LICENSE](LICENSE).
