# iOS Whitaker's Words integration

The iOS target now embeds the dependency-free Swift port directly in `iOS/WhitakersWords` and copies the four original WORDS data files from `iOS/WhitakersWordsData` into the app bundle. It performs all lookup work offline and does not launch the macOS `words` executable.

The UIKit interface mirrors the primary macOS workflow: Latin/English direction selection, search, Ada-style results, show/hide inflection detail, back/forward navigation, recent history, adjustable monospaced text, loading/unknown/error states, and sharing.

Open `iWords.xcodeproj`, select the `iWords (iOS)` scheme, and build for an iOS 15 or later simulator/device. The macOS target and its existing dependencies are unchanged.
