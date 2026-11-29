# CLAUDE.md: working notes for future sessions

Read `ARCHITECTURE.md` first. Hard rules:
- `GameCore` stays Foundation-only. All state changes go through `GameEngine.apply`.
- Never consume randomness outside `state.rng`. Never let the AI read the opponent's hand or the RNG state.
- Do not add rulebook text, official card wording or published scenario layouts.
- Every engine change needs a test in `Tests/GameCoreTests`.

## Session log
### 2026-11-29: session 1
- Environment: the cloud workspace had **no Swift toolchain**. The linked Mac had no folders shared and exposes only a Linux VM, so **nothing has been compiled or tested yet**.
- Wrote the Phase 1 code: GameCore (hex, terrain, model, engine, AI, scenario, persistence), the SpriteKit/SwiftUI app, 17 XCTest cases and docs.
- Python spot check of the hex maths: neighbours, distance and line drawing are consistent.

## Known defects / risks
- Uncompiled code. Expect a few compile fixes on first `swift build`, especially Swift 6 concurrency warnings and SwiftUI API availability on your SDK.
- `hex(at:)` hit-testing is O(n) per mouse move. Fine for 132 hexes, but optimise for large maps.
- Hidden keyboard-shortcut button for G may not fire on all macOS versions. Move it to `.commands` if it doesn't.
- Rules values are placeholders (RULES_IMPLEMENTATION.md).

## Next steps
1. `swift build && swift test` on the Mac, then fix errors.
2. Play a full game vs the AI and log balance issues.
3. Verify the official rules and start Phase 2.
