# Roadmap

## Phase 1: Playable foundation (code complete, compile/test pending on a Mac)
- [x] Swift package that opens in Xcode, with a native macOS SwiftUI + SpriteKit app
- [x] Interactive 12×11 hex battlefield with procedural terrain, pan and zoom, grid toggle
- [x] British and German infantry drawn as figure formations that lose figures on casualties
- [x] Deterministic rules engine: cards, sector activation, movement, LOS, dice combat, retreats, medals, turns
- [x] Original demo scenario "Ridge 104"
- [x] Heuristic AI opponent (async) and hotseat mode with a hand-over screen
- [x] Autosave and continue, plus command history replay
- [x] XCTest rules suite (36 tests)
- [x] Mechanics updated from rules research (dice faces, terrain, close combat, HQ symbols)
- [x] Planning AI tuned with the Python simulator (`Tools/sim`)
- [ ] **Build and run `swift test` on a Mac, then fix any compile errors** ← next step
- [ ] Undo of moves before dice are rolled

## Phase 2: Rules completeness
- [x] Movement before battle, real section-card deck, top/bottom board
- [x] Gaining Ground and Battle Fury
- [x] Machine guns and mortars
- [x] Objective medals (temporary/permanent)
- [x] Wire tokens and wire clearing, mine craters, shell crater tokens, sunken lane, fortified buildings, hill sight lines
- [x] Reserve artillery with the targeting template, Observation Advantage, No-Man's-Land shelling
- [x] Bombers, Recon draw-two, Time Pressure, Breakthrough, all medal objective types
- [x] All 16 rulebook scenarios (local content) and a scenario selection screen
- [x] Machine Gun Cross Fire (one combined roll; panel checkboxes or Shift-click; the AI uses it)
- [x] Combat cards: all 29 titles, 40 cards, with reaction windows and the HQ economy (⚠ Three on a Match cost unverified)
- [x] Tactic cards (18): full 58-card Command deck
- [x] Scenario special rules from the rulebook

## Phase 3: Visual modernisation
- [x] Dashed sector boundaries with flank labels for each player
- [x] Chunky, expressive soldier figures; distinct infantry, machine gun and mortar teams with type badges; idle motion; toppling casualties
- [x] Command card design (title, illustration, order medallion, sector strip, effect box) and a fanned hand with select-then-play
- [x] Trench network with sandbags, revetments, duckboards, dugouts and ladders; irregular shell craters
- [x] Opening artillery bombardment; per-weapon fire effects (rifle volley, machine-gun burst, mortar arc)
Isometric tilt and lighting, shaders for mud and water, explosion and smoke particles, weather, audio, animated dice, camera easing.

## Phase 4: AI and scenarios
Difficulty levels (Recruit to Field Marshal), Monte Carlo look-ahead, historical scenario framework, scenario editor, tutorial.

## Phase 5: Product refinement
Tanks, more armies, campaigns, replays UI, performance work, online multiplayer (lock-step on the command stream), Xcode app target and signing.
