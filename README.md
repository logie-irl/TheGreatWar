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
- **Layout:** the map takes the full height and everything else is in one left-hand panel (⌘[ hides it). In that panel: Phase, Command cards (C folds them), Unit & terrain, Objectives, Last combat, Battle log, each folding away, plus Play, Deselect and End Turn at the bottom.
- **Cards:** your hand is a cascade in the left panel. Hover a card to see it large over the map. Click a card to bring it to the front. Drag a card onto the map to play it (its sectors and units light up as you drag), or to another place in the hand to reorder (a gold line shows where).
- **Opening bombardment:** each new battle opens with a short barrage over no-man's land, after which you take control. Set Combat animations to Off to skip it.
- **Dice:** attacks roll board-game dice onto the map. Red glow = hit, amber = retreat flag, gold = HQ token.
- **Controls:** scroll to pan, pinch to zoom, G toggles the grid, Esc deselects, ⌘[ and ⌘] collapse the sidebars.
- The game autosaves after every turn to `~/Library/Application Support/TheGreatWar/autosave.json`. Use *Continue Battle* to resume.

## Scenarios
**Choose a Battle** in the main menu lists every scenario found on this Mac, with a map preview, the briefing, each side's starting assets and the victory conditions. Pick your side (or two-player hotseat) and press **To Battle**.

- The original demo, *Ridge 104*, is built in.
- Scenarios transcribed from your own rulebook are personal content and are **not in the repository**. The app reads them from `~/TheGreatWar/LocalContent/Scenarios/` (git-ignored) and from `~/Library/Application Support/TheGreatWar/Scenarios/`. Use **… → Import scenario files** on the battle screen to add more.

## Using pictures of your own cards
The game can show photos or scans of your own physical cards in place of the drawn placeholders.
1. In the main menu, choose **Card Pictures…**. This opens `~/Library/Application Support/TheGreatWar/CardArt/` and writes `cards.template.json` there.
2. Save each card's picture as `<card-id>.png` (or `.jpg` or `.heic`). For example, `advance_left.png` replaces the "Advance Left" card. The ids are listed in `cards.template.json`.
3. **Optional, to match your real deck:** copy `cards.template.json` to `cards.json` and edit it so each entry matches one of your cards: `id` (which also names the picture file), `name`, `sectors` (`left`, `centre`, `right`), `count` (units ordered, `99` = all) and `copies`. The game then deals from that deck.
4. Start a new battle. Hover over a card to enlarge it.

Pictures and `cards.json` stay on your Mac. They are never bundled into the app or committed to git. Keep it that way if you share the code, because the published card art belongs to its publisher.

## Layout
```
Package.swift
Sources/GameCore/          rules engine, model, AI, scenarios, persistence (Foundation only)
Sources/TheGreatWarApp/    App/, Rendering/ (SpriteKit), UserInterface/ (SwiftUI), GameViewModel
Tests/GameCoreTests/       XCTest rules tests
```
See `ARCHITECTURE.md`, `ROADMAP.md` and `CLAUDE.md` (development log).
