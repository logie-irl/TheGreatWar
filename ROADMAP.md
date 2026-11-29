# Roadmap

## Phase 1: Playable foundation (code complete, compile/test pending on a Mac)
- [x] Swift package that opens in Xcode, with a native macOS SwiftUI + SpriteKit app
- [x] Interactive 12×11 hex battlefield with procedural terrain, pan and zoom, grid toggle
- [x] British and German infantry drawn as figure formations that lose figures on casualties
- [x] Deterministic rules engine: cards, sector activation, movement, LOS, dice combat, retreats, medals, turns
- [x] Original demo scenario "Ridge 104"
- [x] Heuristic AI opponent (async) and hotseat mode with a hand-over screen
- [x] Autosave and continue, plus command history replay
- [x] XCTest rules suite (24 tests)
- [x] Mechanics updated from rules research (dice faces, terrain, close combat, HQ symbols)
- [x] Planning AI tuned with the Python simulator (`Tools/sim`)
- [ ] **Build and run `swift test` on a Mac, then fix any compile errors** ← next step
- [ ] Undo of moves before dice are rolled

## Phase 2: Rules completeness
Phase gate (all moves before combat), Take Ground and Battle Fury, wire clearing, mine craters, combat cards with timing windows, HQ tokens, machine guns, mortars, reserve artillery, terrain restrictions, scenario special rules.

## Phase 3: Visual modernisation
Isometric tilt and lighting, shaders for mud and water, explosion and smoke particles, weather, audio, animated dice, camera easing.

## Phase 4: AI and scenarios
Difficulty levels (Recruit to Field Marshal), Monte Carlo look-ahead, historical scenario framework, scenario editor, tutorial.

## Phase 5: Product refinement
Tanks, more armies, campaigns, replays UI, performance work, online multiplayer (lock-step on the command stream), Xcode app target and signing.
