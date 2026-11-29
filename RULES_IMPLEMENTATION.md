# Rules implementation status

**Important:** the official rulebook at commandsandcolors.net has **not yet been checked** by the engine author. Every number below is an *original placeholder* chosen so Phase 1 is playable. None of it is a claim about the published game. Each item marked ⚠ must be checked against the current rulebook edition and errata before Phase 2. Do not copy rulebook wording into the code or UI.

## Implemented (placeholder values)
| Area | Current behaviour | Status |
|---|---|---|
| Turn sequence | Play card → order/move/fire units → end turn, draw to hand size | ⚠ check phase ordering (does all movement precede all combat?) |
| Command cards | Card names sector(s) and an order count. A unit can be ordered if it sits in any listed sector | ⚠ placeholder deck of 12 original cards |
| Sectors | 12 wide: left 0–4, centre 3–8, right 7–11 (overlapping columns) | ⚠ verify the official sector boundaries and dual-sector hexes |
| Infantry | Strength 4, move 2 (or move 1 and fire), range 3, dice 3/2/1 | ⚠ verify all |
| Dice | d6: 1–2 hit, 3 retreat flag, 4–6 miss | ⚠ the published game uses custom symbol dice. Replace with the official face mapping |
| Terrain | See `Terrain.rules`: cover subtracts dice (minimum 1). Woods/wire/building/ruins/bunker stop movement. Woods/hills/buildings block LOS | ⚠ verify each terrain |
| LOS | Blocked by blocking terrain or any unit in an intermediate hex. Hex-line uses cube lerp with nudge | ⚠ rule for lines along hex edges |
| Retreat | One hex per flag towards own baseline, into the best cover. If no hex is free, the unit loses 1 figure instead | ⚠ verify |
| Medals | 1 per unit destroyed. Demo needs 5 | Scenario-defined |

## Not yet implemented
Combat cards, HQ tokens, machine guns, mortars, artillery (field, heavy, reserve), close-combat specifics, reactive cards, tanks, specialists, scenario objectives beyond medals, reinforcements, undo.

## Open questions
- Exact turn-phase semantics and whether ordering happens before any movement.
- Close combat and battle-back rules.
- How HQ tokens are earned and spent.
