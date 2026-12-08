# CLAUDE.md: working notes for future sessions

Read `ARCHITECTURE.md` first. Hard rules:
- `GameCore` stays Foundation-only. All state changes go through `GameEngine.apply`.
- Never consume randomness outside `state.rng`. Never let the AI read the opponent's hand or the RNG state.
- Do not add rulebook text, official card wording or published scenario layouts.
- Every engine change needs a test in `Tests/GameCoreTests`. Mirror rules and AI changes in `Tools/sim` so balance can be re-run without a Mac.

## Session log
### 2026-11-29: session 1
- Environment: the cloud workspace had **no Swift toolchain**. The linked Mac had no folders shared, and the bridge exposes only a Linux VM. **Nothing has been compiled or tested in Swift yet.**
- Wrote the Phase 1 code: GameCore (hex, terrain, model, engine, AI, scenario, persistence), the SpriteKit/SwiftUI app and the docs.

### 2026-11-29: session 1, continued (user on phone)
- **Rules research:** replaced placeholder mechanics with the published structure from secondary sources. The die has 2 Soldier faces plus Burst, HQ, Flag and Deadly. Soldier and Burst hit at range; Deadly also hits in close combat. Infantry rolls 3 dice in close combat and 2/1/1 at range 2/3/4, may move 1 and battle or move 2 without battling, and must close-combat when adjacent to an enemy. Terrain now works by ignoring soldier and flag symbols. HQ tokens are earned from HQ symbols. Section cards order 1, 2, 3 or all units. See `RULES_IMPLEMENTATION.md` for the full status table.
- **Static code review:** set explicit defaults on `@Published` optionals, added `import AppKit` where needed, made the grid-shortcut button invisible but still active, and replaced the deprecated menu style.
- **Python simulator** (`Tools/sim`): AI-vs-AI games showed the greedy AI never closes in, and the Germans won 69%. Replaced it with a per-unit planning AI (fire here, move then fire, or advance, weighed against incoming fire). The new AI beats the old one about 60/40 from either side. Planning vs planning: Germans 54%, British 46%.
- Combat odds are now exact multinomial maths, checked against brute force to 1e-15.
- 24 XCTest cases.

### 2026-11-29: session 1, continued (rulebook PDF and the user's card links)
- First Mac build: GameCore and the tests compiled. Renamed `Unit` to `BattleUnit`.
- Card pictures: the user drops photos into Application Support/TheGreatWar/CardArt as `<card-id>.png`, optionally with a `cards.json`. These files are never committed.
- **Board reoriented:** Germans at the top, British at the bottom. Retreats go along the rows. Sectors are mirrored for the top player. Demo map redrawn with trench lines on rows 1 and 9.
- **The rulebook PDF was readable via WebFetch.** It confirmed dice, infantry, terrain and the 12×11 board. Added the phase rule (no movement after any battle) and the real 40 section cards, including per-sector cards such as Recon in Force, Forward and Out Flanked. Copies per card are assumed.
- Simulator, planning vs planning: British 57%, median 27 turns, about 16 close combats per game.

### 2026-11-29: session 1, continued (Phase 2 start, user away from the Mac)
- **Gaining Ground and Battle Fury:** `PendingAdvance` in state; `.advance` and `.holdGround` commands; the offer lapses on any other command. UI prompt (A / H keys). The AI accepts when it earns a Fury attack, lands on an objective or reaches cover that is at least as good.
- **Machine guns and mortars** added as unit kinds with rulebook stats. Mortars ignore LOS. Drawn as a weapon figure plus crew.
- **Objective medals** (temporary or permanent, one side or either), with markers on the map. Demo: West Crater, The Ruins and East Crater are contestable by both sides.
- Demo now has 9 units a side (one machine gun and one mortar each).
- AI tuning in the simulator (see Tools/sim/README): mirror games 53/47, median 15 turns. The planning AI beats the greedy AI 71% of the time.
- 36 XCTest cases. **Still uncompiled since the Unit → BattleUnit fix.**

### 2026-11-30: session 2 (visual pass)
- The user's Mac build of 191264c succeeded. ~/TheGreatWar is connected to the session, so edits can be written there directly. The Card Pictures folder (Application Support) can't be connected because it is protected.
- New rendering files: `Textures.swift` (soft radial textures, irregular blobs, `SeededRNGBox`), `SoldierArt.swift` (figures, weapons, type badges), `TrenchArt.swift` (trench network, craters), `Effects.swift` (per-weapon fire, explosions, incoming shells).
- `UnitNode` rebuilt: formation slots per type, idle bob, toppling casualties (crew fall before the weapon).
- `BattleScene`: dashed sector lines through the dual-sector hexes, flank labels (upside down for the top player), the opening bombardment (input locked about 3.5 s), shake applied to the world node, not the camera.
- Cards: `CardViews.swift` (`CardArtKind`, `CardIllustration`, `CardFace`, `HandView`). The view model has `selectedCardID`, preview highlighting and `playSelectedCard`. User photos still override the drawn face.
- Computer use: Xcode is granted at click tier only, and the system Open panel is a separate process, so Claude can't open or build the project through the UI. The user must build.
- **This visual pass is uncompiled.**
- Follow-up from user feedback: the battlefield now fills the middle, and the side panels float over it (collapsible; `setInsets` frames the map in the uncovered area; auto-fit until the user pans or zooms). Right-panel sections collapse individually (`@AppStorage`). Board-game dice (`DiceArt`) land beside the target; unit changes in `sync` wait for `busyRemaining`, and the AI waits too. Small persistent blood marks (`BloodArt`, capped at 90). The hand stays inside the bottom panel (clipped), with a 140 ms hover intent, a non-interactive enlarged preview above, and a collapse toggle (C).
- From a user screenshot: the map was height-limited and too small. Everything moved into one left sidebar (300 pt, ⌘[): Phase, Command cards (a `HandColumn` cascade plus the card in play), Unit & terrain, Objectives, Last combat, Log, and a sticky action bar. The bottom panel and right panel were removed; the map gets the full height.

- **Sync gotcha:** `device_commit_files` sometimes wrote a stale copy when the same staging path was reused, so the Mac compiled mismatched files. Always stage under a fresh directory, then compare `sha1sum` of every Swift file on both sides before asking the user to build.

- **Card hit-testing bug:** in `HandColumn`, `contentShape` and the gestures were attached after `.offset`, so every card's hit area stayed at the top slot and hovers, clicks and drags went to the wrong card. Fixed by attaching them before `.offset` and `.zIndex`.

### 2026-11-30: session 2, continued (combat cards, gore, flags)
- GitHub remote: https://github.com/logie-irl/TheGreatWar (was empty; full local history pushed).
- **Combat cards and the HQ economy** (`CombatCards.swift`, `GameEngine` "Attacks and combat cards" section). One shared 20-card deck, 2 dealt to each side, hand limit 5. One card on your own turn and one on the enemy's. End of turn: draw a card or take 2 HQ (4 with Improved Logistics), and optionally turn in a card for +1 HQ if none was played. Reactions (Butt & Bayonet, Return Fire) set `pendingReaction`, which blocks every command except `.react`/`.declineReaction`. `.endTurn` still works and picks a default (draw if there is room, else HQ).
- **HQ costs are placeholders (⚠).** The published card lists don't print them; ask the user to read the costs off their physical cards.
- The AI uses combat cards (`SimpleAI.combatCardChoice`, `withAttackCard`, `reaction`, `endTurnCommand`).
- UI: a "Combat cards · N HQ" sidebar section (hover to read big, click to play/aim/arm); a reaction prompt (Y/N); an end-of-turn choice panel; a "No orders left: End Turn" button that pops up when no unit can move or attack (`outOfOrders`); a banner naming each combat card as it is played.
- Gore: bodies stay on the field (`corpseLayer`, capped at 160 nodes); blood sprays away from the shooter; bigger pools and smears; a burst and a dropped helmet when a unit is wiped out. Stretcher Bearer removals fade instead of falling.
- Flags: `Emblems.swift` draws the Union Jack and the Iron Cross in code. Each unit carries its colours on a staff (German flag = Iron Cross on white); `SideEmblem` is used in the top bar, the unit panel, the victory banner and the hotseat curtain.
- **Uncompiled.** The new tests are in `Tests/GameCoreTests/CombatCardTests.swift`. The old tests pass `combatCards: []` so random reactions can't interfere.

### 2026-11-30: session 2, continued (rulebook scenarios, artillery, sound)
- The owner uploaded the base rulebook PDF. All rules were re-checked against it; `RULES_IMPLEMENTATION.md` is rewritten around it.
- **Rule fixes from the rulebook:** one shared command deck; Battle Fury is a combat card, not automatic; half-hexes on the offset rows are unplayable; section lines run through hexes 3 and 7 of the offset rows.
- **New engine features:** wire and crater tokens (`BattleMap.wire/craters`, `rules(at:)`), mine crater, sunken lane, fortified buildings, hill line of sight, Bombers, reserve artillery (`Artillery.swift`), No-Man's-Land shelling, Recon draw-two, Time Pressure, Breakthrough exits, the medal objective types (`MedalObjective` in `ScenarioRules.swift`), Observation Advantage, roll for first player, Bomber placement set-up phase, per-side starting assets.
- **Scenarios:** all 16 rulebook scenarios are transcribed by `~/scen/gen.py` (cloud workspace, not in the repo) into `LocalContent/Scenarios/*.json`, which is git-ignored, and copied to the Mac. The app loads them from `~/TheGreatWar/LocalContent/Scenarios` and `~/Library/Application Support/TheGreatWar/Scenarios` (`ScenarioLibrary`). Choose them on the new `ScenarioSelectView` (map preview, briefing, assets, side and mode).
- **Sound:** `Audio/SoundFX.swift` synthesises every effect in code (no audio files).
- **Medal clarity:** kill medals and objective medals are shown differently; every medal pops a banner with its reason. A test checks every medal change is explained.
- The Python simulator in `Tools/sim` has not been updated for any of this.
- **Uncompiled.** New tests are in `ScenarioRulesTests.swift`; `testInstalledScenariosLoadAndPlay` plays every local scenario AI-vs-AI.

### 2026-11-30: session 3 (both card decks, zoom, turn banner)
- **Full decks from the owner's inventory:** Command 58 (40 section + 18 tactic, 25 titles) in `Cards.swift`; Combat 40 (29 titles) in `CombatCards.swift`. One definition per title, one instance per copy. `DeckTests` checks titles, copies and costs.
- **Orders are allowances** (`Orders.swift`): a played card becomes `state.orderPlan` (`OrderAllowance` list + `OrderMode`); `canOrder` does a small matching over `state.orderEntries`, so a unit on a section line counts once for either section. The artillery records pseudo ids -1/-2. `orderSectors`/`orderSlot` are gone.
- **Engine split:** `GameEngine.swift` (queries, `dispatch`, moves, medals, turn end), `Attacks.swift` (declare → roll → resolve, reaction windows, `react`), `CardPlay.swift` (command cards, tactics, own-turn combat cards, choices, economy), `Artillery.swift`.
- **Reaction windows:** `PendingReaction.window` + `options` (card ids; Strike First is a Command card id). `attackInProgress` holds a declared attack while the defender decides. The command-card window opens at the active player's first play/order; the waiting command is in `pendingReaction.deferred` and is replayed afterwards.
- **Choices:** `pendingChoice` (Espionage, Mata Hari, Short Supply; `choosingSide` may be the non-active side), `pendingReplacements`, `pendingExtraMove` (Advance Over the Top), `trenchRaid`.
- Units have `fullStrength` (cap for Replacements and Physician).
- UI: tactic cards steel-blue, section diagram on section cards, HQ badge label (`costLabel`, "1?" when unverified), generic reaction prompt, overlays for card options. Zoom buttons and + / − / 0 keys (`BattleScene.zoomStep`). Turn banner (`vm.turnBanner`), coloured active-player pill and map frame, bigger hotseat hand-over screen.
- The owner said to draw our own card pictures: only data and wording matter. The Application Support CardArt folder is still unreadable from here.
- Objectives moved from the sidebar to the top bar (`objectivesBar`, popover for briefing and special rules).
- Ground by year: `Palette.groundYear` (from the scenario's date/campaign, else the players' choice in UserDefaults `ground.year`) tints `terrainFill` and adds late-war pock marks in `drawTerrain`; `scene.refreshGround()` redraws.
- New Soldier die face (standing infantryman with rifle) in `DiceArt`.
- Three on a Match: settled 2026-12-01 from the card (1 HQ, one enemy soldier unit).
- Old `cards.json` deck overrides are ignored (file is now `command-deck.json`). Old autosaves do not load.
- **Uncompiled when written** (no Swift toolchain in the cloud workspace): expect compile fixes on the first Mac build.

### 2026-12-01: releases 1.0 and 1.1
- `Tools/make-app.sh` builds a release, wraps it as `The Great War.app` (icon, Info.plist, ad-hoc signature), copies local scenarios to Application Support and installs into /Applications. `VERSION=x.y bash Tools/make-app.sh`. Tags `v1.0` and `v1.1` are source-only: no app binary is published (personal use, not for distribution).
- 1.1: combat cards beside the command hand, tappable card in play, themed `YearMenu` dropdown, artillery panel reduced to a card and a button, short phase text, battle log in the gear menu, no sound on turn change, menu planes fire bursts, `HowToPlayView.swift` manual-style rules reference, per-army victory fanfares (`victoryBritish` / `victoryGerman` in `SoundFX`).
- The owner built and installed 1.1 on the Mac (all of the above compiled). 121 tests pass.

## Known defects / risks
- Games run long: a median of about 37 turns per side on Ridge 104. Moving the armies closer shortened games but skewed balance heavily to the Germans. Revisit once the order→move→battle phase gate and Combat cards are in.
- The turn is not yet split into phases (see the rules table).
- `hex(at:)` hit-testing is O(n).
- First Mac build (Xcode, macOS SDK 27.2): GameCore and the tests compiled. The app target failed because `Unit` clashed with Foundation's `Unit` (NSUnit). Renamed to `BattleUnit`.

## Next steps
1. `swift build && swift test` on the Mac, then fix errors.
2. Play a full game against the AI and note problems.
3. (Done) Three on a Match read off the owner's card.
4. Letting the owner choose retreat hexes, HQ pool limit.

### Headgear by year
`SoldierArt.headgear(for:year:)` picks what each army wears from `Palette.groundYear` (British cap to 1915, Brodie from 1916; German covered Pickelhaube to 1915, Stahlhelm from 1916). `SoldierArt.headgear(_:front:year:)` draws it; `BloodArt.droppedHelmet` reuses it. `BattleScene.refreshGround()` drops the unit nodes so a year change redraws the figures. French (expansion): kepi in 1914, Adrian helmet from 1915; see `docs/expansions/french-army-plan.md` on `expansion/french-army`.


### Optional graphics (session 4)
`GraphicsOptions` (Rendering/GraphicsOptions.swift) holds six UserDefaults switches, `gfx.figures`, `gfx.terrain`, `gfx.lighting`, `gfx.effects`, `gfx.dressing`, `gfx.interface`, all on by default, set from the gear menu's Graphics submenu through `vm.setGraphics` (which redraws through `scene.refreshGround()`). Every new visual checks its switch, so "All off" gives the 1.1 look. New files: `Atmosphere.swift` (time of day and weather picked from the battle name and year, hung on the camera), `TerrainDetail.swift` (detailed woods, building, ruins, bunker; fields, hedgerows, ruts, crater water, lasting shell damage). Written without a compiler in the session; first build on the Mac is still to come.

### Machine Gun Cross Fire (session 4)
`Command.crossFire(unitIDs:targetID:)` -> `GameEngine.performCrossFire` (Attacks.swift) validates every gun with `crossFireBlocker`, orders and marks them on a copy of the state, emits `GameEvent.crossFire(attackers:target:dice:)`, then runs the normal `rollAttack`/`finishAttack` with `AttackInProgress.partnerIDs` set; `combinedFire` builds the single `AttackPreview` (dice summed, cover once). Queries for the UI and AI: `crossFireCandidates(for:in:)`, `crossFireOptions(attackers:in:)`, `crossFirePreview(attackers:target:in:)`, `canCrossFire(_:at:in:)`. UI: `vm.crossFireGuns` / `toggleCrossFire` / `hexShiftClicked`, checkboxes in the unit panel. AI: `SimpleAI.crossFireChoice`. Tests: `CrossFireTests.swift` (9 tests, not yet run).

### State at the end of session 4 (2026-12-01)
- `main` @ GitHub holds, all written without a compiler and not yet built: headgear by year, the six optional graphics groups, Machine Gun Cross Fire. The Mac copy at `~/TheGreatWar` matches `main` (checksums verified). First job next session: `swift build`, then `swift test`, fix what the compiler reports.
- `expansion/tanks` (cloud workspace only, not pushed; a bundle was sent to the owner): engine core for Mark IV and A7V, see the Status section of `docs/expansions/tanks-plan.md` on that branch. Not on the Mac, so it cannot break the `main` build.
- `expansion/french-army`: plan only (blue uniforms, kepi 1914 and Adrian helmet from 1915 recorded). No code yet; it follows Tanks.
- Pushing branches other than `main`, tags and GitHub releases are not permitted from the cloud session.

### Session 5 (2026-12-01): every scenario in both expansion books
- Work is on `expansion/french-army` (which sits on `expansion/tanks`); the Mac folder holds that branch. Neither expansion branch is on GitHub.
- Engine additions for the scenario books are listed in the Status sections of `docs/expansions/tanks-plan.md` and `docs/expansions/french-army-plan.md`: Mark I, Whippet, Schneider and Saint-Chamond tanks, field artillery, water, bridges, church, bunker and stream terrain, the `vacant`, `retained` and `perUnit` objective kinds, sudden death, and several single-scenario rules.
- 37 scenario files were added to `LocalContent/Scenarios/` (21 to 40 and 41, 43 to 58), which makes 56 with the base game. Generators: `~/scen/gen_tanks.py` and `~/scen/gen_french.py`; map annotators `~/scen/extract.py` and `~/scen/frmap.py`. All of that is in the cloud workspace only.
- Reading the maps: in the Tanks book and the Nivelle pages a green mound with a dark side is a hill and a brown bowl is a mine crater; on the Verdun pages hills are drawn as brown mounds. Bunkers are pale stone blocks; a fort is a group of them and counters can hide some.
- `testInstalledScenariosLoadAndPlay` plays every local scenario AI against AI, so it is the first check of all of this once the code builds.
- Later the same day (173 tests green on the Mac before this): Engineer, Spotter and Forward Observer abilities, tanks in Machine Gun Barrage, tanks turning to face their road, the 30-token HQ pool, the owner's choice of retreat hex (`RetreatChoice`, offered after the fact and cleared by the next command; the AI loop waits up to 12 s for the player), and taking back a move (view model only: a snapshot kept while no dice have rolled).
- Git tidied the same evening: `main` was fast-forwarded to the top of `expansion/french-army` (which already contained `expansion/tanks`) and pushed, so GitHub `main` holds both expansions. The two expansion branch names are kept locally as markers only; new work goes on `main`.

## Session 6 notes (built as version 1.9: 185 tests, 0 failures)

- GitHub `main` = the 1.9 source; the Mac copy matches it. Build on the Mac only: `swift build`, `swift test`, `VERSION=x.y bash Tools/make-app.sh`.
- Also in 1.9: four AI levels (`AIDifficulty`, `SimpleAI.Weights`, untuned), manual saves and a replay viewer (`SaveFile`, `SaveStore`, `GameViewModel(restoring:)` / `(replaying:)`), generated skirmishes (`Skirmish.make`), the speech bubble as a child of its unit, the end-of-turn panel opening by itself after a card that orders nothing, "Drag units to move" in the gear menu, a larger Take Back Move button, Quick Battle and Card Pictures removed from the menu.
- Still to build from the owner's list: guided tutorial, accessibility and scalable text, scenario editor, online multiplayer. Campaign ideas not built: a choice of sector to attack, carry-over between battles.
- Skirmish screen rebuilt: live `ScenarioMapPreview`, year strip, army badges, `MenuBackdrop` behind.
- `Nation.canadian` (presentation only; `Nation.parent` is `.british` for every rule, uniform and sound). Red Ensign in `Emblems`, `UnitNames.canadianDivisions`, `SkirmishOptions.canadian`. `ScenarioDefinition.nation(of:)` treats a lower side named "Canadian" as the Canadian Corps, so the Vimy files need no change.
- Campaigns: `GameCore/Campaign.swift` (`CampaignLink`, `CampaignProgress`: a line of sectors, a win moves the front forward one, a loss back one, never behind the start; won when the last sector falls). App side in `Sources/TheGreatWarApp/Campaign/`: `CampaignCatalogue` (a generated seven-battle campaign plus one per library group of three or more numbered battles), `CampaignStore` (`campaigns.json` beside the saves), `CampaignView` and `CampaignMap`. `GameViewModel.campaign` and `SaveFile.campaign` carry the link; `RootView` records the result when the battle view closes. The campaign rules are the game's own, not from the rulebooks; nothing carries over between battles except the front.

### 2026-12-02: session 6, continued (built as 1.10: 191 tests, 0 failures)
- Campaign map now has a choice of sector: `CampaignProgress` holds `held` sectors in lanes (`rows`) and columns; attack the first column or a neighbour of a held sector; a loss gives up the most advanced held neighbour; won on holding a sector in the last column. Carry-over (`hqBonus`: +2 after a win, +1 per supporting neighbour after the first, at most 4) is applied by `Campaign.battle(for:progress:carryOver:)` and can be switched off on the screen. Progress file is now `campaigns-v2.json`; 1.9 progress is not read.
- Skirmish: `SkirmishOptions.objectives` (default on; temporary medal hexes in the middle, picked after all other random draws so the ground for a seed is unchanged) and `.personnel` (set-up choice through `BomberPlacement.allowed`).
- AI: `SimpleAI.dice(of:atRange:)` gives each tank model its own dice in `exposure`; a tank target counts double for elimination; Engineers fortify their own hex when idle, exposed and with 5 or more HQ (`Weights.fortifies`, off for Recruit).
- Replays: when a recorded command no longer applies, the viewer shows the saved final position instead of stopping.
- `LevelBalanceTests` prints `LEVELS` lines (computer against itself, each pairing from both seats, 32 games). After retuning Recruit and Veteran: Veteran v Recruit 23-9, Commander v Veteran 24-8, Field Marshal v Commander 21-11. It also caught the AI adding a combat card to an attack it could not afford to order under Direct From HQ; fixed in the engine (`notEnoughHQ`) and the AI. The computer-opponent picker is on the scenario, skirmish and campaign screens, not the main menu.
- Text size: `Palette.textScale` (UserDefaults `ui.textScale`: 0.9, 1.0, 1.15, 1.3) multiplies `Palette.title` / `Palette.body` and the How to Play fonts; `RootView` re-identifies its content when it changes. `TextSizePicker` is in the gear menu and on the main menu. Card faces and SpriteKit labels on the map are not scaled. Choose a Battle now fills the window with its controls in a pinned bottom bar.
- Also on 2026-12-02 (1.11 built by the owner; the items after it uncompiled when written): hover descriptions on `ScenarioMapPreview` (unit first, then ground); end of battle offers Battle Survey, Roll of Honour, Main Menu and the roll no longer starts itself; the roll can be scrolled back once at rest (NSEvent scroll monitor); text size change is applied 0.35 s after the choice because rebuilding the screen under an open menu crashed.
- Tutorial: `UserInterface/Tutorial.swift` (`Tutorial.scenario`, `Tutorial.steps` with a `done` test per step, `TutorialPanel`); `GameViewModel.tutorialStep` is advanced from `refresh()`. Started from the main menu against a Recruit.
- Scenario editor: `ScenarioEditor/ScenarioEditorView.swift` (`EditorStore`, tools for ground, wire, craters, fortified positions, units with personnel and strength, objectives; details for name, briefing, year, lower army, first move, medals, shelling, assets). Engine helpers in `Scenario.swift`: `blank(name:)`, `terrainCode(at:)`, `setTerrainCode(_:at:)`, `problems`. Saves to the Application Support Scenarios folder under the group "My Scenarios" with ids `custom-…`; the draft is kept in `editor-draft.json` so a playtest (`vm.fromEditor`) returns to it. Fixed 12 by 11 board only; no labels, reinforcements or scenario-specific special rules yet.
- Roads and bridges can be turned: `ScenarioDefinition.turns` (`HexTurn`, steps of 30° clockwise) becomes `BattleMap.rotations`; `BattleScene` moves a road's art, or a bridge's nodes named "span", into a rotated holder. Appearance only. `ScenarioMapPreview.drawFeature` draws a small picture for every terrain type (used by the chooser, Skirmish and the editor). A playtest shows a Back to Editor button in the top bar.

## Version 2.0 (2026-12-02)
Built 2026-12-02 20:34 (194 tests, 0 failures). The owner's milestone: core game, Tanks! and The French Army, with skirmish, campaign map, tutorial, scenario editor, four computer levels, saves and replays, text size. `Tools/make-app.sh` now defaults to 2.0. The cloud session cannot push tags, so the `v2.0` tag is made on the Mac (`git tag v2.0 && git push origin v2.0`) after `main` is pushed. Not built: online multiplayer, VoiceOver and keyboard play on the map.
- A first `v2.0` tag was pushed from the Mac at 7874b3f before `main` had been pushed, and the `git reset --hard origin/main` that went with it rolled the Mac's tracked files back; they were restored from the cloud copy. Lesson: never hand over a tag or reset command until the push it depends on has happened. The tag is to be moved to the built commit with `git tag -f v2.0 && git push -f origin v2.0`.
- Main menu regrouped: four large entries (Continue Battle, Choose a Battle, Skirmish, Historical Campaign) and a two-column block of small ones; the separate hotseat entry is gone. Editor has Reset to grassland. Since 3.0 the menu is four large entries and one line of small ones (Saved Battles, Editor, Settings, Quit); the Tutorial moved into Settings; `SettingsView` (a screen, not a sheet, so a text size change redraws it in place) holds text size, How to Play, Save energy, Fast drawing, Germans at the bottom, drag to move and wildlife.
- House cards (the owner's request, not from the board game; off by default): `CombatEffect.strafingRun`, `CombatLibrary.house` (Strafing Run: 3 copies, 2 HQ, with the Command card, 4 dice of ranged fire at any enemy soldier unit, no line of sight, cover applies, not against tanks). `GameEngine.newGame(houseCards:)` adds them and sets `GameState.houseCards`, which a replay reads. `HouseCardsToggle` (UserDefaults `rules.houseCards`) is on the scenario, skirmish and campaign screens. `Effects.strafingPass` flies a biplane over the target. Tests: `HouseCardTests.swift`. More house cards go in `houseJSON` with a new effect case.
- Board flip: `Palette.boardFlipped` (UserDefaults `view.flipped`, gear menu "Germans at the bottom") turns the drawing half a circle in `BattleScene.center`; `Palette.atTop(side)` replaces every "Germans are at the top" assumption in the drawing code (figure facing, weapon and tank facing, exits, sector lines). Display only.
- Facial hair: `SoldierArt.facialHair(for:year:variant:)` by army and year (British moustaches until 1916, French beards, German upturned moustaches; fewer from 1917), drawn in `head(_:front:y:variant:)` on figures facing the viewer. Figures seen from behind show it too: moustache ends past the cheeks, a beard fringe under the jaw, side-whiskers.
- 2.1 built and installed 2026-12-02 23:28; 198 tests, 0 failures after the strafing test was corrected (its target stood on its own baseline, so a Flag cost a figure). `main` pushed. The `v2.0` tag stays at 5edcb5f.
- 2026-12-08: campaign map animated (`CampaignMap.draw`): sweeping staff-map arrows (`sweep`, `attackArrow`) in the attacker's colours (British blue-white-red, German white-black-white, French tricolour) that push out of held ground into every sector open to attack, hold, fade and push again; the chosen attack is bolder and fainter arrows show where it leads next. A 62-point margin on the left gives start-line attacks room. The front line crawls, flags stir, and the last battle's sector flashes when the map appears.
- Energy (macOS flagged the game as using significant energy): `Palette.frameRate(saving:active:full:)` and the "Save energy" switch (UserDefaults `power.saver`, on by default; gear menu and main menu). The battlefield runs at 30 frames a second when saving, 60 otherwise; the menu backdrop was 60 and is now 30, or 15 when saving or dimmed behind another screen (`MenuBackdrop(dimmed:)`); the campaign map 30 or 15; the Roll of Honour is capped at 30. Everything drops to 5 while the window is not in front (`controlActiveState`), and Low Power Mode forces the saving on.

## Version 3.0 (2026-12-08): drawing performance
Why: macOS flagged the game for energy use. Nearly all art was live `SKShapeNode`s, which SpriteKit prepares on the CPU every frame and cannot batch.
- `Rendering/Bakery.swift`: `Bakery.flatten(terrainLayer, margin:)` turns the finished ground (tiles, decoration, trenches, frame, title plate) into one sprite, at the end of `drawTerrain` and again in `didMove(to:)` (no view exists when the scene is first configured). `Bakery.figure(key) { build }` renders a soldier, machine gun, mortar or crew figure once at 4x and returns a sprite with the anchor at the node's old origin; the key holds side, nation, year, facing, graphics setting and pose. `render` goes through `MainActor.assumeIsolated` because `SKView` is main-actor and the art code is not.
- `BattleScene.onReady` (set by the view model to `refresh`) redraws the units once the view exists, so they are built from baked figures.
- Not baked: tanks, field guns, flags, unit bases and rings, tokens (wire, craters), highlights, effects.
- Gear menu: "Fast drawing" (UserDefaults `gfx.baked`, default on; off restores live shapes), "Show performance counters" (SpriteKit's FPS, node and draw counts), "Save energy".
- Not done: stopping rendering entirely while idle (flags and the breathing bob never stop), texture atlases, `ignoresSiblingOrder` batching.
- Written without a compiler or a screen. Things to check on the first run: the ground lines up with the grid and units; nothing is cropped at the board edge; figures sit where they did; zoomed right in, the ground is a little soft (it is baked at screen resolution).
- Wildlife (`Rendering/Wildlife.swift`, gear menu "Wildlife", UserDefaults `gfx.wildlife`): every 9 s or so one small event by year: crows crossing, a hare in open country, a rat along a trench, songbirds from a wood. `startle(at:)` makes ground animals bolt and flushes birds from a nearby wood when a shell lands. Own random numbers; no rules. Layers `wildlifeLayer` (under units) and `skyLayer` (over them). No sounds yet.
- Trenches by army (`TrenchArt.Builder`, from the nation holding that half of the board): British sandbags and timber posts; German wider cut, close planking, wattle-faced parapet with stakes, concrete dugouts and slab shelters; French gabions and log revetment. Communication trenches now wind (`winding`) instead of having fire bays. New details: fire-step, roofed shelters, saps with a listening post, signboards on communication trenches, blown-in stretches that grow more common with `Palette.groundWear`.
- 3.0 built and installed 2026-12-08 19:53: clean on the first pass, 199 tests, 0 failures. `main` pushed. Nothing in it has been seen on screen by Claude: baking, wildlife, the trench styles and the campaign arrows all await the owner's screenshots and the performance counters.
