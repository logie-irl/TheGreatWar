# The Great War (provisional title)

A native macOS tactical wargame prototype inspired by the card-driven, hex-and-sector command system of WWI board wargames. Swift, SwiftUI and SpriteKit. No third-party dependencies.

> ## ⚠ Personal use only: not for sale or distribution
>
> This is a private, non-commercial hobby project. The owner wrote it for their own use alongside a copy of the board game they own. **It is not for sale, and it may not be sold, distributed, published or used commercially in any form.**
>
> *Commands & Colors: The Great War* and all related names, game systems, rules, card titles, scenarios, artwork and trademarks are the property of **PSC Games** and of the game's designer, **Richard Borg**, and/or their licensors. All rights belong to them. This project is not affiliated with, endorsed by, sponsored by or approved by PSC Games or Richard Borg. If you enjoy the game, please buy it from PSC Games.
>
> The repository contains no publisher artwork, rulebook text or scenario layouts. Card titles are used only as identifiers. Card rules text is the owner's own paraphrase, and all art is drawn procedurally in code. Rulebook scenario transcriptions stay on the owner's machine (`LocalContent/`, git-ignored). See `ASSET_LICENSES.md` and `RULES_IMPLEMENTATION.md`.
>
> If you are a rights holder and would like anything changed or removed, open an issue and it will be dealt with promptly.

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

**Install as an app (version 1.0)**
```sh
bash Tools/make-app.sh
```
This builds a release, wraps it as `The Great War.app` with its icon and version, signs it for this Mac, copies your local scenario files to `~/Library/Application Support/TheGreatWar/Scenarios`, installs the app into `/Applications` and opens it. Set `VERSION=1.1` in front to build a later version. The app is for this Mac only: it is not notarised and is not meant to be passed on.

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

## Cards and artillery in the side panel
- Command cards are on the left with the combat cards beside them. The card in play sits underneath: click it to read it in full, with the orders it gives this turn.
- **Reserve artillery**, when the scenario has it, is one card and a **Fire artillery** button. Press it, then pick the target hex on the map.

## The two card decks
- **Command deck:** 58 cards, 25 titles (40 Section cards, 18 Tactic cards). Section cards are brass with a small Left / Centre / Right diagram showing the orders in each section. Tactic cards are steel-blue.
- **Combat deck:** 40 cards, 29 titles, maroon with the HQ cost on a wax seal that stays visible in the hand list.
- Hover a card (or Tab to it) to see its full face. Return plays the focused card.
- Reactions stop the game at the right moment and ask **Play** or **Pass** (Y / N).
- All card faces are drawn in code. Titles are the published ones; the rules text is paraphrased.

Optional: to show your own photos of your cards, choose **Card Pictures…** in the main menu and save each picture in the folder it opens as `<card-id>.png` (the ids are in `cards.template.json`, written there). Pictures stay on your Mac and are never committed.

## How to Play
**How to Play** in the main menu opens a nine-chapter rules reference laid out like a printed manual: numbered steps, call-out boxes and tables for units, terrain, dice, cards, artillery and medals. The unit and terrain tables are read from the game's own data, so they always match play.

## Top bar and ground
- The top bar shows the turn, whose turn it is (in the side's colour), the goal and every medal objective with its current holder. Click **GOAL** for the briefing and special rules.
- Each change of turn is announced across the map. In hotseat play a full-screen hand-over names the next player before any cards are shown.
- The ground follows the year of the battle: green fields in 1914–15, brown, churned and shell-pocked by 1917–18. For battles with no historical date (the demo, quick battles, the non-historical scenarios) choose the year on the scenario screen, beside Quick Battle, or in the gear menu during play.
- Headgear follows the year as well: British service caps and German cloth-covered Pickelhauben in 1914–15, Brodie helmets and Stahlhelme from 1916.
- Gear menu → Graphics switches six groups of optional visuals on or off (figures, terrain depth, lighting and weather, combat effects, map dressing, interface polish), so each can be tried on its own.
- Machine Gun Cross Fire: select a machine gun, tick other guns under Cross Fire in the unit panel (or Shift-click them), then click a target all of them can hit. One roll, and the target's cover counts once.

## Camera
Pinch or use the **+ / −** buttons in the corner of the map (keys `+`, `-`, and `0` to fit the whole battlefield). Scroll to pan.

## Layout
```
Package.swift
Sources/GameCore/          rules engine, model, AI, scenarios, persistence (Foundation only)
Sources/TheGreatWarApp/    App/, Rendering/ (SpriteKit), UserInterface/ (SwiftUI), GameViewModel
Tests/GameCoreTests/       XCTest rules tests
```
See `ARCHITECTURE.md`, `ROADMAP.md` and `CLAUDE.md` (development log).
