# The Great War (provisional title)

A native macOS tactical wargame prototype inspired by the card-driven, hex-and-sector command system of WWI board wargames. Swift, SwiftUI and SpriteKit. No third-party dependencies.

> Personal development prototype. All art, card text, rules wording and scenarios are original placeholders. See `ASSET_LICENSES.md` and `RULES_IMPLEMENTATION.md`.

## Requirements
- macOS 14 or later (the project brief targets macOS 26; raise `platforms` in `Package.swift` once your toolchain supports `.v26`)
- Xcode 16 or later (Swift 5.10+), Apple Silicon recommended

## Build and run

**Xcode (recommended)**
1. Unzip, then open `Package.swift` in Xcode. Xcode treats a Swift package as a project.
2. Pick the `TheGreatWar` scheme and *My Mac*.
3. Press ⌘R to run, or ⌘U to run the rules-engine tests.

**Terminal**
```sh
swift build
swift test            # rules engine tests
swift run TheGreatWar # launches the game window
```

To make a distributable `.app` bundle later, create an Xcode macOS App target that depends on the local `GameCore` package and reuses `Sources/TheGreatWarApp` (see ROADMAP).

## Playing (Phase 1)
- **New Battle (vs AI)**: you command the British against a heuristic German AI.
- **Local Multiplayer**: hotseat play. The outgoing player's hand is hidden behind a hand-over screen.
- **Each turn:** play a Command Card, then click gold-ringed units in the activated sector. Green hexes are moves and red hexes are targets. Infantry may move 1 and battle, or move 2. Units next to an enemy must close-combat it. Hover a hex for terrain effects and exact attack odds. Press End Turn (⌘↩) when done.
- **Controls:** scroll to pan, pinch to zoom, G toggles the grid, Esc deselects, ⌘[ and ⌘] collapse the sidebars.
- The game autosaves after every turn to `~/Library/Application Support/TheGreatWar/autosave.json`. Use *Continue Battle* to resume.

## Layout
```
Package.swift
Sources/GameCore/          rules engine, model, AI, scenarios, persistence (Foundation only)
Sources/TheGreatWarApp/    App/, Rendering/ (SpriteKit), UserInterface/ (SwiftUI), GameViewModel
Tests/GameCoreTests/       XCTest rules tests
```
See `ARCHITECTURE.md`, `ROADMAP.md` and `CLAUDE.md` (development log).
