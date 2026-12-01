# Tanks Expansion: implementation plan

Branch `expansion/tanks`, created from `main` at `13afad8` (release 1.1). Planning only: no gameplay code is on this branch yet.

## Status (2026-12-01)

First slice: the engine core of milestones T1 and T2. **Compiled on the Mac on 2026-12-01 with all 10 tank tests passing** (142 tests in all). Scenarios 19 and 20 were then transcribed into `LocalContent/Scenarios/` with the tank-only objective (`MedalObjective.unitKind`); that step is not yet compiled.

Done in code:

- `Sources/GameCore/Tanks.swift`: `TankModel` (Mark IV male, Mark IV female, A7V), `TankSpec`, `TankState`, bog dice, step movement, hit confirmation, taking ground and the bonus combat, recovery and ditching.
- `UnitKind.tank`, `BattleUnit.tank`, `UnitPlacement.tank` (scenario files can place tanks), `GameState.tankBonus`.
- Hooks: `legalMoves`/`performMove` (one hex per command, wire crushed, buildings stop it battling), `preview` (tank dice, male cannon at range 2, Tankschreck, tank as a target), `applyOutcome` and reserve artillery (confirmation roll), `finishAttack` (mandatory taking of ground), `inflict` and breakthrough (2 medals, 1 when ditched), turn reset.
- Commands `recoverTank`, `ditchTank`; events `tankBogRolled`, `tankConfirmRolled`, `tankRecoverRolled`, `tankDitched`.
- App: `TankArt.swift` (Mark IV and A7V hulls, tokens, bogged and ditched looks, wreck), unit panel rows with Recover and Ditch, dice and messages for the new rolls, AI recovery and bog-risk weighting.
- `Tests/GameCoreTests/TankTests.swift`: 10 tests.

Second slice (2026-12-01, written without a compiler, first build still to come):

- Tank models: Mark I male and female (a bog die on every hex, no free recovery die), Whippet (3 hexes, 3 dice in close combat, 2 recovery dice). `TankSpec` gained `bogEveryHex`, `moveAllowance` and `closeDice`.
- `UnitKind.fieldArtillery`: gun and four crew, moves 1 and may not then battle, range 7 with no line of sight needed, Deadly sides at 2 or 3 hexes when it can see the target, immune to Tankschreck.
- Terrain: fordable waterway (`~`: soldiers stop and may not battle, tanks and guns cannot enter), impassable waterway (`R`), bridge (`+`), footbridge (`x`, soldiers only). `Terrain.isImpassable(for:)` is honoured by movement, tank steps, taking ground and retreats.
- Medal objectives: `vacant` (held while no enemy stands on the group), `retained` (kept after leaving until the enemy moves in), `suddenDeath`, `soldiersOnly`.
- Scenario rules: tank token overrides and captured tanks on `UnitPlacement`; a stuck tank that is ordered every turn and gives a medal per token (`immobile`, `alwaysOrdered`, `tokenMedals`); a short opening hand (`SideAssets.openingHand`); concealed tanks (`concealedTanks`).
- App: field gun and Whippet art, water and bridge tiles.
- Scenarios 21 to 40 transcribed into `LocalContent/Scenarios/` by `~/scen/gen_tanks.py` (cloud workspace, not in the repo). Units come from the rulebook's text layer; terrain was read by eye from the maps.
- `Tests/GameCoreTests/TankScenarioTests.swift`: 10 tests.

Scenario rules not enforced (each is stated in the scenario's own special rules): a bridge is not damaged by artillery; reserve artillery ignores the concealed-tanks rule; scenario 30 counts all eight buildings drawn on its map where the text says seven.

- Machine Gun Barrage takes in a tank that carries machine guns (female Mark I and IV, A7V, Whippet) and has not moved this turn: 1 more die and a second attack (`joinsMachineGunBarrage`).

Not done yet:

- T0 shared prep (scenario `requires`, tolerant saves, fortified position, waterway, objective fields).
- Female tanks in Machine Gun Barrage; the card audit (T3).
- Simplifications to revisit, each marked ⚠ in the code: every trench on a tank's own half of the board counts as its friendly trench line; Flags alone start no confirmation roll; the reserve artillery three-of-a-kind does not override the free Flag; a tank may exit for a breakthrough without having started its turn on the baseline; stop terrain ends a tank's move as it does for infantry.

## 1. Sources

| Source | Edition | Used for |
|---|---|---|
| *The Great War: Tank Expansion, Rules & Scenarios* (owner's PDF, `TGW-Rulebook-Exp1.pdf`) | PDF dated 19 November 2015, 43 numbered pages printed as 23 spreads | All rules and scenarios below. Page numbers are the booklet's own. |
| *The French Army Expansion, Rules & Scenarios* (`TGW-Rulebook-Exp2.pdf`) | PDF dated 17 January 2018 | Only for the special-personnel deployment table for scenarios 21–40 (p. 13) and the Engineer's tank bonus (p. 10). |
| Base rulebook | April 2015 printing, already the reference in `RULES_IMPLEMENTATION.md` | Unchanged base rules. |

The scenarios are printed in the rulebook itself; there is no separate scenario booklet. Rules text and maps stay out of the repository, as for the base game: scenario layouts go in `LocalContent/Scenarios/` (git-ignored) and card and rules wording in the app is paraphrased.

### Missing or unclear source material

| # | Gap | Effect |
|---|---|---|
| G1 | The two **Unit and Terrain Summary Sheets** listed in the components (p. 3) were not supplied. | The rulebook pages are used instead. Nothing known to be missing, but the sheets could not be cross-checked. |
| G2 | The components list says "21 WWI battle scenarios" (p. 3). The booklet prints **22**, numbered 19–40. | The catalogue below follows the booklet (22). |
| G3 | Scenario 24 is dated 24 August 1917 in the contents and the French book, 23 August in its own heading (p. 27). | Cosmetic. The heading's date is used. |
| G4 | The **printed card faces** are not available, only the owner's summaries. Several tank rules turn on whether a card says "soldier unit" or "battlefield unit". | See the card table (section 6); four rows are marked "confirm on card". |
| G5 | The rulebook does not say how tanks interact with Battle Fury, Short Supply, Replacements or Physician. | Rulings proposed in section 6, to be approved before coding. |
| G6 | **Machine Gun Cross Fire** is still not implemented in the base game. Female tanks, the A7V and the Whippet "may not cross fire" (pp. 12–15). | No work needed for tanks until Cross Fire exists; the exclusion is recorded so it is not forgotten. |
| G7 | **Engineer** figures are needed to repair a damaged bridge (p. 19), and the book says they are "not available". | They arrive with the French Army expansion. On this branch a damaged bridge stays damaged. |
| G8 | Map layouts are images in the PDF. | Not a missing source: each map must be transcribed hex by hex, as was done for scenarios 1–18. Unit counts in the catalogue are deliberately left for that step. |

## 2. What the game has today

Inspected at `13afad8`.

| Area | Real path and type | State for tanks |
|---|---|---|
| Scenario loader | `Sources/GameCore/Scenario.swift`: `ScenarioDefinition`, `UnitPlacement`, `legend`; `Sources/TheGreatWarApp/Scenarios/ScenarioLibrary.swift` reads JSON from `LocalContent/Scenarios` and Application Support | Works. Needs `UnitPlacement.tank`, new legend codes, `requires`. |
| Units | `Sources/GameCore/Model.swift`: `UnitKind { infantry, machineGun, mortar }`, `UnitTypeDef`, `BattleUnit` (`strength`, `fullStrength`, `bomber`), `UnitKind.isSoldierUnit` (always true today) | Needs two kinds and a tank state. `isSoldierUnit` already exists as the hook for the card audit. |
| Map and terrain | `Hex.swift` (`HexCoord`, `Sector`), `Terrain.swift` (`Terrain`, `TerrainRules`, `BattleMap` with `wire` and `craters` overlays, `rules(at:)`) | Works. Needs fortified position, waterway, bridge. |
| Movement | `GameEngine.swift`: `reach`, `legalMoves`, `performMove`, `afterMove`, `pendingExtraMove` | The step-by-step extra move added for Advance Over the Top is the pattern tank movement reuses. |
| Combat | `GameEngine.preview`, `Attacks.swift`: `performAttack` → `rollAttack` → `finishAttack`, `AttackInProgress`, `applyOutcome`, `applyRetreats`, `inflict` | Works for figures. Needs a tank branch for confirmation, flags and medal value. |
| Gaining ground | `PendingAdvance`, `.advance` / `.holdGround` | Optional today. Tanks make it mandatory and add a free bonus combat. |
| Reserve artillery | `Artillery.swift`: `fireReserveArtillery`, `rollArtillery`, `shell`; `ScenarioRules.artillery`; pseudo order ids −1 / −2 | Works. Needs the tank confirmation hook in `shell`. |
| Orders | `Orders.swift`: `OrderAllowance` (`battlefieldOnly`, `artilleryOnly`, `kinds`), `OrderPlan`, `canOrder` | Works. `battlefieldOnly` and `kinds` already express what tanks need. |
| Cards | `Cards.swift` (58), `CombatCards.swift` (40), `CardPlay.swift`, reaction windows in `Attacks.swift` | Works. Needs the audit in section 6. |
| Medals | `ScenarioRules.swift`: `MedalObjective`; `GameEngine.inflict` awards exactly 1 medal; `canExit` / `.exitBattlefield` awards 1 | Needs per-unit medal value and new objective conditions. |
| AI | `SimpleAI.swift`: per-unit move / fire scoring, `exposure`, `cardValue`, `reaction` | Works. Needs bog risk, recovery and ditch choices. |
| Save format | `GameState` (synthesised `Codable`), `Persistence.swift`, autosave JSON | Fragile: any new stored field breaks old saves. Fixed by shared prep S2. |
| Artwork | `Rendering/SoldierArt.swift`, `UnitNode.swift`, `TerrainArt.swift`, `Emblems.swift`, all drawn in code | No tank or gun art. New `TankArt.swift`. |
| Python simulator | `Tools/sim` | Stale since the rulebook pass. Not extended for tanks. |

## 3. Unit inventory

All from the Tank Specifications, pp. 12–16.

| Unit | Page | Tokens | Move | Bog roll | Dice (close, then range 2–4) | Type | Recovery dice | Medals | In scenarios |
|---|---|---|---|---|---|---|---|---|---|
| Mark IV male | 12 | 1 | up to 2 | none for the 1st hex, 1 die per later hex | 4 · 3 (Deadly hits) · 2 · 1 | male | 1 | 2 | 19, 23–33, 37, 38, 40 |
| Mark IV female | 12 | 1 | up to 2 | as male | 4 · 3 · 2 · 1 | female | 1 | 2 | 19, 25–32, 37 |
| German A7V | 13 | 2 | up to 2 | as Mark IV | 4 · 3 (Deadly hits) · 2 · 1 | male **and** female | 1 | 2 | 20, 34, 36–39 |
| Captured Mark IV | 13 | 1 | as Mark IV male | as Mark IV | as Mark IV male | male (always) | 1 | 2 | 37, 40 |
| Mark I male / female (Mark IV model stands in) | 14 | 1 | 2 | 1 die for **every** hex moved | as Mark IV male / female | male / female | 0 | 2 | 21, 22 |
| Whippet (bonus; no model in the box) | 15 | 1 | up to 3 | as Mark IV | 3 · 3 · 2 · 1 | female | 2 | 2 | 35, 38, 39 |
| Field artillery (on the board) | 16 | gun + 4 crew | 1, and then no battle | — | 3 close · 2 · 2 · 2 · 1 · 1 · 1 (range 7), no line of sight needed; Deadly also hits at range 2–3 **with** line of sight | soldier unit | — | 1 | 27, 29 |

Common to every tank: range 4; no ranged fire at an adjacent enemy; always ignores the first Flag; never retreats (pp. 8–15).

### What belongs to the model and what to the owner

| Belongs to the **model** (`TankModel`) | Belongs to the **owner** (`BattleUnit.side`) or the scenario |
|---|---|
| Starting tokens, move allowance, which hexes need a bog roll | Which side orders it and which hand its cards come from |
| Dice by range, whether Deadly hits at range 2 (male) | Who gains the medals when it is destroyed (the owner's opponent) |
| Male / female / both: female may join Machine Gun Barrage and take a ranged bonus combat; male may only take a close bonus combat (p. 9) | Which trench line is "its own friendly trench line", where no bog roll is made (p. 11) |
| Recovery dice gained when ordered (0, 1 or 2) | Which baseline it exits from for breakthrough medals (2 per tank, p. 17) |
| Medal value 2, or 1 once ditched (p. 11) | The captured-tank marker: a Mark IV owned by the German side is always male (p. 13) |
| | Scenario overrides: extra tokens (Fray Bentos 3, Mitchell's tank 2), starts bogged and may not recover (24), ordered every turn for free (24), may not be targeted until revealed (40) |

So a captured tank is not a new model. It is `model: .markIVMale` with `side: .german` and a `captured` flag that only changes its marker.

## 4. Tank states and transitions

```
                 confirmed hit, no tokens left
   ┌──────────────────────────────────────────────────────────► DESTROYED
   │                                                              ▲   ▲
OPERATIONAL ──bog roll shows a Deadly──► BOGGED DOWN ──owner──► DITCHED
   ▲                                        │   ▲  chooses after
   └────────recovery roll shows an HQ───────┘   └─ a failed recovery
```

| Transition | Exact trigger | Source |
|---|---|---|
| Strength | Tokens are placed at set-up. Each confirmed hit removes one. With none left, the next confirmed hit removes the model. A Mark IV therefore survives one confirmed hit; an A7V two. | pp. 5, 10 |
| Hit confirmation | Every Burst rolled against a tank, and every Deadly that would normally hit (close combat; Bomber at range 2; reserve artillery On Target; male cannon at range 2), is **re-rolled once, together**. Each Burst on the re-roll is a confirmed hit. Soldier results never hurt a tank. No HQ tokens from the re-roll. | p. 10 |
| Extra confirmation die | +1 die on the re-roll when the tank is bogged, when it is ditched, when the hits came from artillery (field or reserve), or when they came from a male tank's cannon. | p. 10 |
| Flags | The first Flag is always ignored. A tank never retreats. Each further Flag adds one die to the confirmation roll. A three-match reserve artillery hit overrides the free Flag: all symbols count. | p. 10 |
| Terrain | A tank gets no protection and no Flag-ignoring from any terrain. | pp. 10, 18 |
| Operational → bogged | A bog roll is made (a) for each hex moved after the first (Mark I: every hex), (b) +1 die on entering forest, buildings, rubble, trench, shell crater, mine crater or a fortified position, (c) +1 die when taking ground after a close combat. The dice are **cumulative** for that step. Any Deadly bogs the tank. No roll for wire, or for a trench hex in its own friendly trench line. | pp. 10–11 |
| Effect of bogging | Cannot move. If it bogged while moving, it may not battle this turn. If it bogged while taking ground, no bonus combat. | p. 11 |
| Bogged → operational | The tank must be **ordered**. Roll the model's recovery dice plus up to 3 more bought at 1 HQ each. Any HQ symbol recovers it and it may move and battle this turn. No HQ tokens are collected from this roll. | p. 11 |
| Failed recovery | It stays bogged, may still battle at −1 die, and the owner may now ditch it. | p. 11 |
| Bogged → ditched | Owner's choice straight after a failed recovery. A ditched tank cannot move, battle or recover. It is targeted like a bogged tank. It is worth only 1 medal. | p. 11 |
| Wire | Wire does not stop a tank. Entering a wire hex removes the wire. | p. 8 |
| Buildings | No ranged or close combat on the turn it moves onto a building hex. | pp. 8–9 |
| Waterway | Impassable to tanks and field artillery, even where fordable, unless there is an intact bridge. | pp. 18–19 |
| Taking ground | **Mandatory** after a successful close combat, unless the tank entered terrain this turn that stops further movement, or the combat came from Strike First, Surprise Ambush or Butt & Bayonet. | p. 9 |
| Bonus combat | After taking ground without bogging: one optional extra combat per turn. Female: close, or ranged if no enemy is adjacent. Male: close only. If it succeeds the tank must take ground again and roll again. | p. 9 |
| Morale effect on others ("Tankschreck") | A soldier unit attacked **in close combat** by a tank may not ignore Flags. Exceptions: a unit on a building hex, and field artillery, keep their terrain's Flag protection. | pp. 9, 16 |
| Medals | 2 per tank destroyed (1 if ditched); 2 per tank that exits for a breakthrough; scenario 24 also gives 1 per token removed from Fray Bentos. A unit must start its turn on the enemy baseline to exit. | pp. 11–17, 27 |

Engine representation (new file `Sources/GameCore/Tanks.swift`):

- `enum TankModel: String, Codable { markIVMale, markIVFemale, markIMale, markIFemale, a7v, whippet }` with a `TankSpec` table holding the "model" column above.
- `struct TankState: Codable { model; tokens: Int; condition: .operational | .boggedDown | .ditched; captured: Bool; hexesMovedThisTurn: Int; bonusCombatUsed: Bool; canRecover: Bool }` stored as `BattleUnit.tank: TankState?` (nil for every existing unit, so old saves and scenarios are untouched).
- `UnitKind` gains `.tank` and `.fieldArtillery`. `isSoldierUnit` becomes `self != .tank`.
- New commands: `.recoverTank(unitID:, hqDice:)`, `.ditchTank(unitID:)`. New events: `tankBogRolled`, `tankBogged`, `tankConfirmRolled`, `tankTokenRemoved`, `tankRecoverRolled`, `tankRecovered`, `tankDitched`.
- Tanks move **one hex per `.move` command**, up to the model's allowance. Each step makes its own bog roll, which is how the printed examples work, and it lets the player choose the path. `performMove` already supports follow-on steps for Advance Over the Top.

## 5. On-board field artillery beside off-board reserve artillery

They are different things and stay different in the code.

| | Reserve artillery (base game) | Field artillery (this expansion, p. 16) |
|---|---|---|
| Where it is | Off the board: `ScenarioRules.artillery[side]` | On the board: a `BattleUnit` of kind `.fieldArtillery` |
| How it is ordered | One order of a section card that is not battlefield-only, or Artillery Bombard; recorded as pseudo unit −1 / −2 | Like any battlefield unit, by section |
| Cost | 1 HQ per targeting die | Nothing |
| Targeting | Template and targeting dice, no range or sight limit, always fires first | Range 7, fixed dice by range, no line of sight needed, must not have moved |
| Can it be attacked | No | Yes: 4 crew, 1 medal |
| Class | Not a battlefield unit | Battlefield **soldier** unit |
| Cards that name "reserve artillery" | Apply | Do not apply |
| Against a tank | +1 confirmation die | +1 confirmation die |

`OrderAllowance.artilleryOnly` (Artillery Bombard's fire-twice mode) keeps matching only negative ids, so it can never order a field gun. `battlefieldOnly` allowances (Assault, Forward, Storm of Fire…) accept a field gun and refuse the reserve artillery, as today. In the side panel the reserve artillery card is unchanged; a field gun is selected on the map like any unit and is labelled "Field artillery".

## 6. Card compatibility table

Audit of the 58 Command and 40 Combat cards as implemented in `Cards.swift`, `CombatCards.swift` and `CardPlay.swift`. Only cards whose legal targets or effect change are listed. "RB" = stated in the tank rulebook; "ruling" = my proposal where the rulebook is silent.

| Card | Wording that matters | Tank | Field artillery | Basis |
|---|---|---|---|---|
| Assault, Forward, Storm of Fire, Direct From HQ, Whistles & Bugle Calls, Counter Attack | "battlefield units" | Can be ordered | Can be ordered | RB p. 8: a tank is a battlefield unit |
| Recon, Probe, Attack, Recon in Force, Out Flanked | units in a section | Can be ordered | Can be ordered | RB p. 8 |
| Infantry Assault | infantry only | No | No | card |
| Rush & Rotation | "soldier units" | No | Yes by class, but it may move only 1 hex. **Confirm on card** | G4 |
| Big Show | Soldier → infantry; Deadly → machine gun or mortar; Flag → any battlefield unit | Only on a Flag result | Only on a Flag result | card |
| Replacements | restores figures | No (tokens are not figures) | Crew on a Flag or HQ result | ruling, G5 |
| Artillery Bombard | reserve artillery twice, or any 1 unit | The "any 1 unit" mode may order a tank | The "any 1 unit" mode may order it; the fire-twice mode never does | section 5 |
| Strike First (Command, reaction) | defender battles first | A tank may use it, but then cannot take ground | May use it | RB p. 9 (printed there as "First Strike") |
| Advance Over the Top | "soldier unit" | No | Yes by class. **Confirm on card** | G4 |
| Battle Fury | "battlefield unit" after a successful close combat | Proposed: not for tanks, which have their own single bonus combat ("only one bonus combat during a turn") | No (cannot gain ground) | ruling, G5; RB p. 9 |
| Body Armour | your soldier unit, ranged attack, cancels Soldier hits | Not applicable (Soldiers never hit a tank) | Yes | card |
| Box Barrage, Shell Shortage | "reserve artillery" | Affect reserve artillery fire **at** a tank as normal | Never apply to a field gun's own fire | section 5 |
| Butt & Bayonet | defender battles back | A tank may use it; no taking ground | Yes | RB p. 9 |
| Gas Attack, Lice | "enemy soldier unit" must take every Flag | No effect on a tank | Applies | card |
| Hand Grenade | "your soldier units" in close combat | No | Yes | card |
| Hold at All Costs | all your battlefield units ignore all Flags | Applies: no Flag ever becomes a confirmation die | Applies, and it beats Tankschreck (later card wins) | card + rule on conflicts |
| Lost Messenger | reduces orders to 1 battlefield unit | That unit may be a tank | May be the gun | card |
| Machine Gun Barrage | ordered machine-gun units | Female tanks, A7V and Whippet may be included: two attacks at +1 die, no move, no taking ground. Male Mark IV and Mark I may not | No | RB pp. 12–15 |
| Messenger Pigeons | battlefield unit | Yes | Yes | card |
| Mortar Barrage, Reposition | mortar / machine-gun teams | No | No | card |
| Physician | ordered soldier unit, figures | No | Crew, yes | ruling, G5 |
| Return Fire | battlefield unit fires back | Yes (range 4, line of sight, not adjacent to an enemy) | Yes | card |
| Short Supply | any battlefield unit to its baseline | Proposed: allowed for an operational tank only; a bogged or ditched tank cannot be relocated | Yes | ruling, G5 |
| Stretcher Bearer | soldier unit on its last figure | No | A gun with 1 crew left, yes | card |
| Surprise Ambush | summary says "your soldier units"; the rulebook implies a tank can use it | Yes, and then it cannot take ground. **Confirm on card** | Yes | RB p. 9, G4 |
| Three on a Match | target unverified | Unresolved until the card is read; if a tank can be targeted the hit must be confirmed | — | G4 |
| Trench Foot | enemy **soldier** unit moving | Cannot be played on a tank | Can | card |
| Trench Raid, Wire Cutters | infantry | No (a tank removes wire by driving over it) | No | card; RB p. 8 |
| Tankschreck (not a card) | soldier unit in close combat with a tank | — | Exempt | RB pp. 9, 16 |

Code changes: `UnitKind.isSoldierUnit` is already used by Gas Attack, Body Armour, Trench Foot, Stretcher Bearer, Physician and Advance Over the Top, so most rows come from changing that one property. The rest are explicit checks in `CardPlay.combatTargets`, `CardPlay.ownTurnBlocker`, `Attacks.reactionOptions` and `GameEngine.barrageSecondAttack`.

## 7. What the player sees, and what the AI weighs

**Before committing a move.** When a tank is selected, each reachable hex shows the bog check for stepping there: the number of dice and the chance of bogging, which is `1 − (5/6)ⁿ` (17% for 1 die, 31% for 2, 42% for 3). The hover panel lists why ("2nd hex +1, trench +1"). Wire hexes show "wire will be crushed". Hexes that would forbid battle this turn (buildings) say so. Close-combat previews against a tank show the confirmation step: "2 results to confirm, 3 dice, 42% to remove a token".

**At normal map scale.** One hull drawn in code per tank (`Rendering/TankArt.swift`: rhomboid Mark IV, boxy A7V, small Whippet), in the owner's colour with the owner's emblem. Strength is a row of small tank-silhouette pips under the hull, one per token. Bogged: the hull tilts, mud splashes at the tracks and an amber wrench badge appears. Ditched: the hull greys out with an open hatch and a grey "1" medal badge. A captured Mark IV carries an Iron Cross panel. A field gun is a gun figure with up to four crew, drawn like the mortar team. Conditions are also written in the unit panel and exposed to VoiceOver.

**Recovery.** Selecting a bogged tank offers "Recover" with a stepper for 0–3 HQ dice and the success chance, then "Ditch" if the roll fails.

**AI.** `SimpleAI` already scores each move by attack value, advance and exposure. For a tank step it adds
`− pBog × (value of the attack it would lose this turn + exposure from sitting still with +1 confirmation die + expected HQ cost to recover)`.
It therefore accepts a 17% risk to reach a firing position, avoids a 42% step unless it wins a medal or objective, and prefers its own trench line and open ground. It orders a bogged tank to recover when the tank is under threat or needed, buys HQ dice only above a reserve of 2 HQ, and ditches only when the tank is likely to be destroyed anyway (saving the opponent one medal). The AI never reads dice in advance: it uses the same public probabilities shown to the player.

## 8. First playable battle: Scenario 19, then 20

**Scenario 19, British Tanks – Opening Action 1 (p. 22).** Non-historical. Both sides: 5 Command cards, 2 Combat cards, 6 HQ, reserve artillery 4. British move first and roll the No-Man's-Land shelling. 5 medals. British have one Mark IV male and one Mark IV female, one token each.

Trace from set-up to victory, with what each step needs:

| Step | Needs | Exists today? |
|---|---|---|
| Load the map: trenches, wire, units, two tanks | `UnitPlacement.tank: TankModel?`, tokens | New (small) |
| Deal cards, HQ, artillery, shelling | `SideAssets`, `shellNoMansLand` | Yes |
| British play a section card and order the male tank | `canOrder` treats it as a battlefield unit | Yes |
| Move 1 hex, then a 2nd | Step moves; bog roll on the 2nd hex; wire crushed | New (`Tanks.swift`) |
| Fire at range 2 with 3 dice, Deadly hits | `preview` tank dice table | New |
| Close combat with 4 dice; defender may not ignore Flags | Tankschreck in `preview` | New |
| Defender driven out: tank must advance, rolls to bog, may battle again | Mandatory `PendingAdvance`, bonus combat | Extends existing |
| German infantry and reserve artillery hit the tank | Confirmation re-roll in `finishAttack` and `Artillery.shell` | New |
| Tank bogs; later recovers or is ditched | `.recoverTank`, `.ditchTank` | New |
| Tank destroyed: 2 medals (1 if ditched) | Medal value in `inflict` | Extends existing |
| "A British tank on any hex beyond the German front trench line" at the start of the British turn: 1 temporary medal | `MedalObjective` with a unit filter (`tank`) over a listed set of hexes | Small extension |
| Germans may take a medal on a Recon card | `timePressureSide` | Yes |
| Save, quit, continue | S2 tolerant decoding; `TankState` is `Codable` | Shared prep |
| AI plays either side | Section 7 | New |

**Scenario 20, German Tank – Opening Action 2 (p. 23).** Same assets; Germans move first and shell. Adds the **A7V**: 2 tokens, both male and female (Deadly at range 2 **and** eligible for Machine Gun Barrage and a ranged bonus combat). The medal objective is mirrored (a German tank beyond the British front trench line), which proves the objective is owner-relative.

## 9. Scenario catalogue

22 scenarios, booklet pp. 22–43. Titles are as printed, except three place names where the booklet has a misprint (it prints "Coucelette", "Flesquieres" and "St. Quientin"). Assets are Command cards / Combat cards / HQ / reserve artillery, German first, then British. "Bonus" marks material the booklet itself labels as bonus. Terrain and unit counts beyond the special units are read off the maps at transcription (G8).

| # | Title | Page | Medals | German | British | First | Tanks and new units | Special rules and objectives | Status |
|---|---|---|---|---|---|---|---|---|---|
| 19 | British Tanks – Opening Action 1 | 22 | 5 | 5/2/6/4 | 5/2/6/4 | British | Mk IV male, Mk IV female | Tank beyond the German front line (start-turn temporary); time pressure on the British | Printed |
| 20 | German Tank – Opening Action 2 | 23 | 5 | 5/2/6/4 | 5/2/6/4 | German | A7V (2 tokens) | Mirror of 19; time pressure on the Germans | Printed |
| 21 | Somme (High Wood) – 15 September 1916 | 24 | 7 | 5/3/8/3 | 6/4/8/3 | British | Mark I ×4 (two male, two female) | 3 medals while no German holds the trenches round High Wood; 1 for the Switch Trench; time pressure | Printed |
| 22 | Somme (Flers-Courcelette) – 15 September 1916 | 25 | 6 | 6/3/8/4 | 6/3/12/4 | British | Mark I ×3 (one male, two female); fortified positions | Any German trench; 4 buildings majority (Germans start with 1); time pressure | Printed |
| 23 | Messines Ridge – 7 June 1917 | 26 | 6 | 2\*/0/0/4 | 6/4/10/4 | British | Mk IV male ×2 | Germans stunned: start with 2 cards, draw 2 on turns 1–2, then hold 4; breakthrough (2 per tank); time pressure | Printed |
| 24 | Passchendaele (Fray Bentos) – 23 August 1917 | 27 | 5 | 5/2/6/3 | 4/2/6/4 | British | Mk IV male "Fray Bentos", 3 tokens | Tank starts bogged and may not recover; ordered every turn in addition to the card; 1 medal per token removed, 2 for the tank; both sides score enemy front-line trench; time pressure on the Germans | Printed |
| 25 | Cambrai (Siegfried Stellung Line) – 20 November 1917 | 28 | 8 | 5/3/8/4 | 5/3/12/4 | British | Mk IV male and female | Breakthrough; German trench medal; time pressure | **Kickstarter bonus** |
| 26 | Cambrai (Siegfried Stellung Line – Part 2) – 20 November 1917 | 29 | 8 | 5/3/8/4 | 5/3/12/4 | British | Mk IV | As 25 | **Kickstarter bonus** |
| 27 | Cambrai (Flesquières Ridge) – 20 November 1917 | 30 | 8 | 5/3/10/4 | 5/3/10/4 | British | Mk IV male and female; **field artillery ×2** | Breakthrough (2 per tank); British 2 temporary medals per Flesquières building hex occupied; Germans 1 temporary medal while the British hold none, and start with 1; time pressure | Printed |
| 28 | Cambrai (Havrincourt Village) – 20 November 1917 | 31 | 8 | 5/2/10/5 | 6/3/8/4 | British | Mk IV; fortified position | 1 medal per building hex occupied, kept until a German reoccupies it; time pressure | Printed |
| 29 | Cambrai (Graincourt) – 20 November 1917 | 32 | 7 | 4/3/10/5 | 6/3/8/4 | British (verify) | Mk IV male and female; **field artillery ×2**; fortified positions | No shelling; per-building medals as 28; time pressure | Printed |
| 30 | Cambrai (St. Quentin Canal) – 21 November 1917 | 33 | 10 | 6/4/10/3 | 6/4/10/3 | British | Mk IV; fortified position | Canal is a fordable waterway; footbridge for soldier units only; 7 buildings majority worth 2; time pressure | Printed |
| 31 | Cambrai (Fontaine-Notre-Dame) – 23–25 November 1917 | 34 | 8 | 5/4/10/4 | 5/4/10/4 | British | Mk IV male and female | 10 buildings majority (Germans start with 1); time pressure | Printed |
| 32 | Cambrai (Bourlon Village & Wood) – 23–25 November 1917 | 35 | 9 | 5/4/10/4 | 5/4/10/4 | British | Mk IV | 9 buildings majority (Germans start with 1); **sudden-death** British win when no German unit occupies any Bourlon Wood hex at the start of their turn; time pressure | Printed |
| 33 | Cambrai (German Counter Attack) – 30 November 1917 | 36 | 7 | 5/4/8/3 | 5/2/7/3 | German (verify) | Mk IV male | No shelling; 4 buildings of Gouzeaucourt majority (Germans start with 1) | Printed |
| 34 | St. Quentin – 21 March 1918 | 37 | 6 | 5/3/10/4 | 5/3/6/4 | German | A7V | German breakthrough (2 per tank); German temporary medal; time pressure on the Germans | Printed |
| 35 | Colincamps – 26 March 1918 | 38 | 6 | 5/3/8/4 | 5/3/8/4 | German (verify) | **Whippet**; fortified position | No shelling; 5 buildings majority (British start with 1); time pressure on the Germans | **Whippet bonus** |
| 36 | Second Battle of Villers-Bretonneux – 24 April 1918 | 39 | 6 | 5/3/10/4 | 5/3/10/4 | German (verify) | A7V | No shelling; German medal per building hex; German breakthrough; time pressure | Printed |
| 37 | Villers-Bretonneux (Tank vs Tank) – 24 April 1918 | 40 | 5 | 6/3/8/4 | 6/3/8/3 | verify | A7V; **captured Mk IV ×2**; British Mk IV male (Mitchell, 2 tokens) and females | No shelling | **Kickstarter bonus** |
| 38 | Villers-Bretonneux (Tank vs Tank – Part 2) – 24 April 1918 | 41 | 5 | 4/2/8/5 | 6/3/10/3 | verify | A7V; Mitchell's Mk IV (2 tokens); **Whippets** | No shelling | **Whippet bonus** |
| 39 | Villers-Bretonneux (Tank vs Tank – Part 3) – 24 April 1918 | 42 | 5 | 5/2/8/3 | 4/3/8/3 | verify | A7V; **Whippets** | No shelling | **Whippet bonus** |
| 40 | Niergnies – 8 October 1918 | 43 | 6 | 5/3/8/4 | 5/3/10/4 | British | British Mk IV; **captured Mk IV ×2** | German tanks may not be targeted until the turn after one battles, or until a British unit is adjacent to one; both sides gain 1 temporary medal for occupying an opposing trench hex | **Kickstarter bonus** |

Optional rule, kept separate: the French Army rulebook (p. 13) recommends extra special personnel for scenarios 21–40. That table is implemented on the French branch and applies here only once both are merged.

Verification done for this plan: the 22 numbers, titles and page numbers above were checked against the booklet's contents page (p. 3), the scenario list (p. 21) and each scenario heading. "First: verify" means the "MOVE FIRST" marker could not be attributed to a side from the text layer and must be read off the page when the map is transcribed. For scenarios 33–39 the same applies to which asset block belongs to which side: the table assumes the Germans are listed first, as on every page that was checked by eye (19, 20).

## 10. Proposed changes by file

| Path | Change |
|---|---|
| `Sources/GameCore/Tanks.swift` (new) | `TankModel`, `TankSpec`, `TankState`, `TankRules` (bog dice for a step, confirmation dice, recovery, medal value) |
| `Sources/GameCore/Model.swift` | `UnitKind.tank`, `.fieldArtillery` and their `UnitTypeDef`; `BattleUnit.tank`; `isSoldierUnit`; new `Command` and `GameEvent` cases |
| `Sources/GameCore/GameEngine.swift` | `legalMoves` / `reach` (step moves, wire, waterway, buildings), `preview` (tank dice, Tankschreck, no terrain protection for a tank), `inflict` (medal value), `canExit` (2 medals), mandatory advance |
| `Sources/GameCore/Attacks.swift` | Confirmation step in `finishAttack`; tank Flags; bonus combat; no taking ground after Strike First, Surprise Ambush, Butt & Bayonet |
| `Sources/GameCore/Artillery.swift` | `shell`: confirmation with +1 die; three-match overrides the free Flag |
| `Sources/GameCore/CardPlay.swift`, `Orders.swift` | Section 6 |
| `Sources/GameCore/Terrain.swift` | Bridge, damaged bridge, tank and field-gun restrictions on waterways (on top of S3) |
| `Sources/GameCore/ScenarioRules.swift`, `Scenario.swift` | Objective unit filter; per-building retained medals; sudden death; scenario 23, 24 and 40 special rules as data flags |
| `Sources/GameCore/SimpleAI.swift` | `tankMoveValue`, recovery, ditch, field-gun targeting |
| `Sources/TheGreatWarApp/Rendering/TankArt.swift` (new), `UnitNode.swift`, `Effects.swift`, `Audio/SoundFX.swift` | Hulls, pips, bogged and ditched looks, engine and cannon sounds |
| `Sources/TheGreatWarApp/GameViewModel.swift`, `UserInterface/BattleView.swift` | Bog preview, confirmation read-out, Recover / Ditch controls |
| `Sources/TheGreatWarApp/UserInterface/HowToPlayView.swift` | A "Tanks" chapter |
| `Tests/GameCoreTests/TankTests.swift` (new) | Every row of sections 3, 4 and 6 |
| `LocalContent/Scenarios/19…40_*.json` (not committed) | Transcribed layouts with `requires: ["tanks"]` |

## 11. Milestones

- [ ] **T0 Shared prep** (S1–S4, on `main`).
- [ ] **T1 Scenario 19, playable from set-up to victory.** Mark IV male and female; step movement with bog rolls; wire crushing; tank dice; Tankschreck; hit confirmation from infantry, machine guns, mortars and reserve artillery; mandatory taking ground and the bonus combat; recover and ditch; 2 / 1 medals; the tank-beyond-the-line objective. **Includes save and load mid-battle and the AI playing both sides.**
- [ ] **T2 Scenario 20.** A7V; Machine Gun Barrage eligibility; mirrored objective.
- [ ] **T3 Card audit** (section 6) with the owner's rulings on G4 and G5.
- [ ] **T4 1916–17:** Mark I; fortified positions; scenarios 21–24, including the Fray Bentos rules and the Messines stunned hand.
- [ ] **T5 Cambrai:** field artillery; waterway, bridge, footbridge; per-building medals; sudden death; scenarios 25–33.
- [ ] **T6 1918:** scenarios 34 and 36; captured tanks (37, 40) with the Niergnies hidden-target rule; Whippet bonus scenarios 35, 38, 39.
- [ ] **T7 Finish:** How to Play chapter, sounds, AI tuning over all 22 scenarios, `RULES_IMPLEMENTATION.md`.

## 12. Acceptance checks for T1

1. Scenario 19 appears in the picker and starts; two tanks stand on their printed hexes with one pip each.
2. A Mark IV moving 2 hexes onto open ground rolls exactly 1 bog die; onto a trench as its 2nd hex, 2 dice; 1 hex onto a crater, 1 die; into its own trench line, none (unit tests with fixed seeds).
3. A bogged tank cannot move; ordered, it rolls 1 recovery die plus bought dice; an HQ symbol frees it and no HQ token is gained.
4. Three Bursts and a Soldier against a Mark IV re-roll exactly three dice (four if it is bogged); Soldiers never remove a token.
5. Two Flags against a tank: no retreat, one extra confirmation die.
6. A Mark IV in close combat rolls 4 dice and the infantry it attacks in a trench cannot ignore Flags; the same infantry in a building can.
7. After a successful close combat the tank is moved onto the hex without a prompt, rolls to bog, and is offered one bonus combat (close only for the male).
8. Destroying a tank gives 2 medals; a ditched one gives 1; the medal test in `MedalTests` still accounts for every medal.
9. With a British tank beyond the German front trench line at the start of the British turn, the British hold 1 temporary medal; it is lost when the tank leaves or dies.
10. Save during the German turn, quit, Continue Battle: the tank's tokens and bogged state are restored and the replay log matches (`SaveGame.replay`).
11. Ten AI-vs-AI games of scenario 19 finish with a winner, issue only legal commands, and both tanks move at least once in most games.
12. With `Expansions.installed` empty, scenario 19 is listed as "Requires Tanks Expansion" and cannot be started; all 121 existing tests pass.

## Coordination and merge plan

Both branches start from the same base commit and both touch the same core files. The table says who owns each change and how the other branch uses it.

| Area | Real path | Owner | How the other branch consumes it |
|---|---|---|---|
| Scenario registration and gating | `Sources/GameCore/Scenario.swift` (`ScenarioDefinition`), `Sources/TheGreatWarApp/Scenarios/ScenarioLibrary.swift`, `ScenarioSelectView.swift` | **Shared prep S1** (lands on `main` first) | Both set `requires` on their scenario files. Each branch adds its own case to `Expansions.installed`; the merge conflict is one line and resolves as the union. |
| Save loading | `Sources/GameCore/GameState.swift`, `Persistence.swift` | **Shared prep S2** | Both add state only as optional or defaulted fields read with `decodeIfPresent`. Neither changes the meaning of an existing field. |
| Fortified position token, waterway | `Sources/GameCore/Terrain.swift` (`BattleMap`, `TerrainRules`), `Rendering/TerrainArt.swift`, `Palette.swift` | **Shared prep S3** (same rules are printed in both rulebooks: Tanks pp. 18–20, French pp. 16–17) | Tanks adds bridge, damaged bridge and the tank and field-artillery restrictions. French adds bunker, church and the "may still battle on a stream" scenario flag. |
| Unit kinds and classification | `Sources/GameCore/Model.swift` (`UnitKind`, `BattleUnit`) | **Tanks** owns new kinds (`tank`, `fieldArtillery`) and `isSoldierUnit`/tank predicates. **French** owns `BattleUnit.specialist` (replacing `bomber`) | French never switches exhaustively on tank kinds outside code Tanks owns. Tanks reads `unit.specialist` only through French-owned helpers once merged; until then it keeps using `bomber`. |
| Card targeting | `Sources/GameCore/CardPlay.swift` (`combatTargets`, `ownTurnBlocker`), `Attacks.swift` (`reactionOptions`), `Orders.swift` (`fits`) | **Tanks** owns the soldier / battlefield / reserve-artillery audit | French adds only specialist effects inside `preview` and the move rules. It does not change who a card may target. |
| Attack resolution | `Sources/GameCore/Attacks.swift` (`rollAttack`, `finishAttack`, `applyOutcome`), `GameEngine.swift` (`preview`, `inflict`) | **Tanks** owns hit confirmation, tank flags and medal values. **French** owns the specialist casualty check and specialist dice changes | Both add to `preview`. Rule: Tanks edits the target-side branch (what a hit means), French edits the attacker-side dice table. The casualty check hooks into `inflict` after figures are removed. |
| Set-up phase | `GameEngine.swift` (`pendingBombers`, `.placeBomber`) | **French** generalises to `pendingPersonnel` / `.placeSpecialist` | Tanks does not touch set-up. Old `.placeBomber` commands stay decodable for saved histories. |
| Unit rendering | `Sources/TheGreatWarApp/Rendering/UnitNode.swift`, `SoldierArt.swift`, `Emblems.swift` | **Tanks**: new `TankArt.swift`, field gun figure. **French**: uniform, flag and specialist figures inside `SoldierArt`/`Emblems` | Each adds new files where possible. The only shared edit is the `switch unit.kind` in `UnitNode.init`; Tanks adds cases, French adds none. |
| AI | `Sources/GameCore/SimpleAI.swift` | Both, in separate functions | Tanks adds `tankMoveValue`, recovery and ditch choices. French adds `placeSpecialist` and specialist-aware scoring. No shared function is rewritten. |
| Objectives | `Sources/GameCore/ScenarioRules.swift` (`MedalObjective`) | **Shared prep S4** for the two generic additions (per-side value; "no enemy unit in group"). Each branch adds its own special kinds | Additive optional fields only. |
| Tests | `Tests/GameCoreTests/` | Each branch adds its own file (`TankTests.swift`, `FrenchArmyTests.swift`) | No edits to the other's file. |
| Docs | `RULES_IMPLEMENTATION.md`, `CLAUDE.md`, `README.md` | Each appends its own section | Append-only, so conflicts are trivial. |

### Shared base changes (one small prep branch, landed on `main` before either expansion merges)

No general expansion framework is proposed. The code shows a need for exactly four small things:

- **S1 Scenario requirements.** `enum Expansion: String, Codable { case tanks, frenchArmy }`; `ScenarioDefinition.requires: [Expansion]?`; `Expansions.installed: Set<Expansion>` (a constant in GameCore, empty on `main`). `ScenarioLibrary` keeps unavailable scenarios in the list but marks them; `ScenarioSelectView` shows "Requires Tanks Expansion" (or French Army) beside the title and disables **To Battle**.
- **S2 Tolerant saves.** `GameState` currently relies on synthesised `Codable`, so any new stored property makes older autosaves undecodable (this already happened between 1.0 and 1.1). Add `saveVersion` and a hand-written `init(from:)` that reads every field added after 1.1 with `decodeIfPresent`. Test: a 1.1 autosave fixture loads on every branch.
- **S3 Two terrain tokens both books print.** Fortified position (stacks +1 Soldier, +1 Flag on the hex's own protection; removed by a three-match artillery hit) as a third overlay set on `BattleMap` beside `wire` and `craters`; waterway as a terrain with a per-scenario `fordable` flag.
- **S4 Two objective fields.** Per-side medal value, and a "held while no enemy unit occupies the group" kind. Both expansions' scenarios use them.

### Merge order

1. `expansion-prep` (S1–S4) → `main`. Both expansion branches then merge `main` into themselves.
2. `expansion/tanks` → `main` (recommended first: it owns the new unit kinds and the card audit, and five French scenarios consume it).
3. `expansion/french-army` → `main`. Its combined-expansion milestones are done after this merge.

The French branch does not need step 2 to be reviewed or merged: without Tanks it builds, runs scenarios 41–53 and labels 54–58 as requiring Tanks.

## Acceptance matrix

| Configuration | Acceptance check |
|---|---|
| Base game only | Existing scenarios, decks and saves work. |
| Base + Tanks | Tank scenarios run without French content. |
| Base + French Army | French non-tank scenarios run; tank-dependent battles identify the missing expansion. |
| Base + both | French tank scenarios use the same tank rules, AI and damage handling as the Tanks scenarios. |

How each row is checked:

- **Base only:** the 121 existing tests pass unchanged; `testInstalledScenariosLoadAndPlay` plays scenarios 1–18; a 1.1 autosave fixture decodes; deck counts stay 58 and 40.
- **Base + Tanks:** `TankTests` pass; scenarios 19–40 load and complete AI-vs-AI with `Expansions.installed == [.tanks]`; no French type is referenced.
- **Base + French:** `FrenchArmyTests` pass with `Expansions.installed == [.frenchArmy]`; scenarios 41–53 complete AI-vs-AI; 54–58 load as unavailable with the label and cannot be started.
- **Base + both:** scenarios 54–58 start; a test asserts that a French tank bogs, recovers, takes confirmed hits and scores medals through the same functions (`TankRules`) as a British Mark IV, and that `SimpleAI.tankMoveValue` is used for both.
