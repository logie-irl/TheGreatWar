# The Great War

A faithful homage to the board game *Commands & Colors: The Great War*, rebuilt as a native macOS tactical wargame. It covers the core game and its expansions, **Tanks!** and **The French Army**, played on the same 12-by-11 hex battlefield with the same card-driven command system, dice and medals. Written in Swift, SwiftUI and SpriteKit, with no third-party dependencies.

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

**Install as an app**
```sh
VERSION=3.0 bash Tools/make-app.sh
```
This builds a release, wraps it as `The Great War.app` with its icon and version, signs it for this Mac, copies your local scenario files to `~/Library/Application Support/TheGreatWar/Scenarios`, installs the app into `/Applications` and opens it. Change `VERSION` to label a later build. The app is for this Mac only: it is not notarised and is not meant to be passed on.

## What is in the game

**The core game**
- British and German infantry, machine guns, mortars and Bombers on a battlefield divided into left flank, centre and right flank.
- Both card decks: 58 Command cards (40 Section, 18 Tactic) and 40 Combat cards, with HQ tokens, reactions on the enemy's turn and the end-of-turn choice of a card or tokens.
- Trenches, wire, craters, woods, hills, buildings, ruins, bunkers, mine craters and sunken lanes; reserve artillery and the shelling of no-man's-land; Gaining Ground, retreats with a choice of hex, Machine Gun Cross Fire.
- Victory medals for units destroyed and for the objective types the scenarios use: temporary, permanent, majority, breakthrough, time pressure and sudden death.

**Tanks!**
- Mark I, Mark IV, Whippet and A7V tanks, with bogging down, recovery and their own dice; field artillery; tanks in a Machine Gun Barrage.

**The French Army**
- The French in horizon blue (dark blue, red trousers and kepi in 1914), with Schneider and Saint-Chamond tanks.
- Special personnel for every army: Officer, Elite, Engineer, Marksman, Light Machine Gun, Heavy Weapons Loader, Spotter (a Forward Observer when attached to infantry) and Flame-thrower (not the British), with the casualty check and fortified positions.
- Rivers, waterways, bridges, footbridges, streams and churches.

**Armies:** British, German, French and the Canadian Corps (the British army under the Red Ensign, as at Vimy).

Rules are enforced by the game: legal moves and targets are highlighted, and the odds of every attack are shown before you commit. `RULES_IMPLEMENTATION.md` lists what is implemented, what is simplified and what is still open.

## Ways to play
- **Choose a Battle:** every scenario found on this Mac, with a map preview, briefing, starting assets and victory conditions. Play either side against the computer, or two players on one Mac with the hand hidden at each hand-over.
- **Tutorial:** a small guided battle against a Recruit, with a coach panel that follows what you do.
- **Scenario Editor:** paint ground, wire and craters, place units with special personnel, set objectives and each side's assets, then save, export or playtest. Saved scenarios appear under "My Scenarios" in Choose a Battle.
- **Historical Campaign:** battles linked on a map of sectors. Attack any sector on the start line or beside one you hold. A win takes it; a loss brings a counter-attack that pushes the front back a sector, and never ends the campaign. Reach the far side of the map to win. With carry-over switched on, a victory and support from neighbouring sectors give you extra HQ tokens for the next attack. There is a built-in campaign from 1914 to 1918, and one for each group of battles in your scenario library. The campaign framework is this game's own and is not part of the board game.
- **Skirmish:** a battlefield generated from your choice of year, ground, size and armies, shown live as you choose, with optional objectives in the middle ground and special personnel picked at set-up.
- **Saved Battles and Replays:** the game saves after every turn (*Continue Battle*); you can also save by hand from the gear menu, and watch any saved battle again from its first move.
- **House cards (optional):** a switch on the battle, skirmish and campaign screens adds this game's own cards to the Combat deck. They are not part of the board game. So far: Strafing Run, where an aircraft attacks any one enemy soldier unit with four dice.
- **Computer opponent:** Recruit, Veteran, Commander or Field Marshal. It plays through the same rules as you and never sees your hand or the dice.
- **How to Play:** a nine-chapter rules reference laid out like a printed manual. Its unit and terrain tables are read from the game's own data.

## Scenarios
The repository contains no published scenario layouts. *Ridge 104*, the skirmishes and the built-in campaign are original and need nothing else.

Scenarios transcribed from your own rulebooks are personal content. The game reads them from `~/TheGreatWar/LocalContent/Scenarios/` (git-ignored) and from `~/Library/Application Support/TheGreatWar/Scenarios/`. Use **… → Import scenario files** on the battle screen to add more. The owner's own library holds 56: the base game and both expansion books.

## Playing a turn
1. Play a Command card: drag it onto the map or select it and press Play. Its sections and the units it can order light up.
2. Order units by clicking those ringed in gold.
3. Move: green hexes are moves. Click, or turn on **Drag units to move** in the gear menu. **Take Back Move** undoes a move until dice are rolled.
4. Battle: red hexes are targets. Hover one for the dice, the cover and the exact odds. Dice roll onto the map: red is a hit, amber a retreat flag, gold an HQ token.
5. End the turn (⌘↩) and choose a Combat card or HQ tokens.

Combat cards sit beside the Command hand, each with its HQ cost on a wax seal. When one can answer an enemy action, the game stops and asks **Play** or **Pass** (Y / N). Reserve artillery, when the scenario has it, is a **Fire artillery** button: press it, then pick the target hex.

## Screen and controls
- The map takes the full height; everything else is in one left-hand panel (⌘[ hides it). The top bar shows the turn, the active side, the goal and each medal objective with its holder.
- Scroll to pan, pinch or **+ / −** to zoom, `0` to fit the battlefield, G for the grid, Esc to deselect.
- The ground and the soldiers' headgear follow the year of the battle: green fields, caps and spiked helmets in 1914–15; churned brown earth and steel helmets by 1917–18. For battles with no date, choose the year on the scenario screen or in the gear menu.
- Tanks are drawn to their real outlines and turn to face the way they drive.
- Gear menu: animation speed, six groups of optional graphics, the battle log, saving, and drag-to-move.

## Art and sound
Since version 3.0 the art is drawn in code once and baked into textures, so the game moves pictures about instead of redrawing shapes every frame; "Fast drawing" in the gear menu switches that off. A "Save energy" switch halves the frame rate.

Everything is made in code: terrain, soldiers, tanks, flags, dice, card faces and every sound effect. There are no image or audio files from the publisher or anyone else. Card titles are the published ones; the rules text on each card is a paraphrase.

Optional: to show your own photos of your Command cards, save each picture as `<card-id>.png` in `~/Library/Application Support/TheGreatWar/CardArt/`. Pictures stay on your Mac and are never committed.

## Not built yet
Online multiplayer, and the rest of accessibility beyond text size (VoiceOver on the map, full keyboard play). See `ROADMAP.md`.

## Layout
```
Package.swift
Sources/GameCore/          rules engine, model, AI, scenarios, persistence (Foundation only)
Sources/TheGreatWarApp/    App/, Rendering/ (SpriteKit), UserInterface/ (SwiftUI), Campaign/, Scenarios/, Persistence/, Audio/
Tests/GameCoreTests/       XCTest rules tests
```
See `ARCHITECTURE.md`, `ROADMAP.md` and `CLAUDE.md` (development log).
