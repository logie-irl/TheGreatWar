# Plan: Machine Gun Cross Fire

**Status: implemented on `main` on 2026-12-01** (engine, panel and Shift-click controls, animation, AI, tests), not yet compiled or run. Differences from the plan as first written are marked *As built*.

## 1. The rule

Source: base rulebook, Ranged Combat, step 2 (p. 13); repeated unchanged in the French Army rulebook (p. 8). In my own words:

- Two or more **ordered machine gun units** may pick the **same enemy unit** as the target of their ranged combat.
- Each gun works out its own number of dice (range, its own terrain, its own card bonuses).
- All of those dice are then **rolled together as one roll**.

Tanks expansion, unit sheets (pp. 8-9): a tank may be included in a Machine Gun Barrage but **may not cross fire**. So cross fire belongs to machine gun units only, and it does combine with Machine Gun Barrage.

### What one roll changes in play

Today two guns firing at one target are two attacks. As one roll:

| | Two separate attacks (now) | Cross fire |
|---|---|---|
| Hits | applied after each roll | summed, applied once |
| Flags | each roll retreats separately; terrain or a card ignores one flag **per attack** | summed; the ignore applies **once**, then one longer retreat |
| Target terrain that ignores a Soldier | once per attack | once for the whole roll |
| Body Armour | cancels the Soldier hits of one attack | one window, cancels the Soldier hits of the whole roll |
| Return Fire | a window after each attack the target survives | one window |
| HQ stars | per roll | summed (still nothing when the played card forbids HQ from rolls) |

This is why the rule matters: cross fire is how machine guns shift a unit out of a trench or bunker.

### Points the rulebook does not settle

Recorded, not invented. Each gets a named constant or a single function so a ruling changes one place.

| # | Question | Working reading | Where |
|---|---|---|---|
| Q1 | Does a "once" ignore (flag, Soldier) apply once to the combined roll? | Yes: it is one roll against one unit. | `crossFireOutcome` |
| Q2 | Return Fire after cross fire: which gun does the defender shoot back at? | *As built:* the first firing gun the defender can legally hit, the lead gun when it can. A defender's choice between guns is not offered yet. | `finishAttack` |
| Q3 | Machine Gun Barrage: may a gun put one of its two attacks into a cross fire and the other elsewhere? | Yes; each attack is declared separately. | `crossFirePartners` |
| Q4 | Must every gun have its own line of sight and range? | Yes: each gun "determines its dice separately", so a gun with no shot contributes nothing and cannot join. | `preview` per gun |
| Q5 | A gun with an adjacent enemy | Cannot join (it must close combat), same as any ranged attack. | existing `mustCloseCombat` |
| Q6 | Can non-machine-gun units join? | No. Tanks explicitly cannot. | `UnitKind.canCrossFire` |

`RULES_IMPLEMENTATION.md` gets these six lines under "Uncertain" when the feature lands.

## 2. Code as it stands

- `Attacks.swift`: `performAttack` (declare) -> `rollAttack` -> `finishAttack`, with `AttackInProgress { attackerID, targetID, close, modifiers, attackerStart, defenderStart, isFury, rolls, preview, cancelSoldierHits }`. One attacker throughout.
- `GameEngine.preview(attacker:target:in:modifiers:)` returns `AttackPreview` (dice, ignores, odds, notes). Machine Gun Barrage adds a die there and allows the second attack through `barrageSecondAttack`.
- Reaction windows `rangedRolled` (Body Armour) and `rangedResolved` (Return Fire) carry one `attackerID`.
- `Command.attack(unitID:targetID:)`; `GameEvent.diceRolled(attacker:target:faces:)`.
- UI: `GameViewModel.attacks` holds one preview per target for the selected unit; `BattleScene.play` draws tracers from one attacker and one dice tray.
- `SimpleAI` scores attacks one unit at a time.

## 3. Design

### Engine (GameCore)

1. `UnitKind.canCrossFire` (true for `.machineGun` only).
2. `Command.crossFire(unitIDs: [Int], targetID: Int)`; two or more ids, order kept (it fixes the roll order for replays).
3. `GameEngine.crossFirePartners(for unitID: Int, target: Int, in:) -> [Int]`: other ordered machine guns of the same side that could legally declare a ranged attack on that target right now (not moved, not already battled unless on their barrage second attack, no adjacent enemy, in range, in sight, not under `noBattle`).
4. `GameEngine.crossFirePreview(attackers:target:in:) -> CrossFirePreview?`: the per-gun `AttackPreview`s plus the combined dice, the ignores taken once, and combined odds (expected hits, retreat chance, elimination chance) computed from the summed dice.
5. `AttackInProgress` gains `partnerIDs: [Int] = []` and `partnerStarts: [HexCoord] = []`, both defaulted so old saves decode.
6. `performCrossFire`: validate every gun exactly as `performAttack` does, mark each as ordered, attacked and counted, then set one `AttackInProgress`. No declare window (ranged).
7. `rollAttack`: when partners exist, re-check each gun at roll time; a gun that is gone or displaced drops out and the rest fire. Roll each gun's dice in order into one array; emit `.crossFireRolled(attackers:target:faces:split:)` where `split` gives dice per gun for the tray.
8. `finishAttack`: score the single array once (Q1), one `applyOutcome`, then one `rangedResolved` window listing all the guns (Q2). `PendingReaction` gains `attackerIDs: [Int] = []`.
9. Nothing changes for a single attacker: `.attack` keeps its exact code path and RNG draws, so existing replays and the 121 tests are untouched.

### Interface

- *As built:* the unit panel shows a Cross Fire box with a checkbox per available gun; with any ticked, only targets every gun can hit are offered, each with the combined dice and odds. Shift-click on a gun toggles it. The chips, `X` key, pulsing guns and per-gun dice tinting below were not built.
- Select an ordered machine gun and point at a target as now. If `crossFirePartners` is not empty the attack preview gains a **Cross fire** row: a chip per available gun (name, range, its dice), all off by default. Toggling a chip updates dice and odds live and draws a faint line from that gun to the target.
- Shift-click on another highlighted machine gun toggles its chip; `X` toggles all. Confirm fires them together.
- Guns that could join pulse softly while a target is previewed, so the option is visible without a tutorial.
- Animation: a tracer burst from every gun, one dice tray with the dice grouped and tinted per gun, one result line ("Cross fire: 2 MGs, 6 dice, 3 hits, 2 flags; trench ignores 1").
- How to Play: a short entry in the Combat chapter. Battle log: one line per cross fire.
- Hotseat and reaction prompts name every firing gun.

### AI

`SimpleAI` gains a pass before single attacks: for each enemy unit in reach of two or more of its ordered guns, compare the best combined shot with the sum of the best separate shots, using expected hits, kill chance and the value of forcing a retreat off an objective or out of cover. It picks cross fire when the combined score is higher; Recruit skips the pass. Same engine calls as the player, no dice foresight.

## 4. Tests (XCTest, GameCoreTests/CrossFireTests.swift)

1. Two guns at different ranges: dice are 3 + 1, one roll event, both marked as battled.
2. Target in a trench with two flags rolled: one ignored, one retreat hex (separate attacks would ignore both).
3. Soldier-ignoring terrain removes one Soldier from the whole roll.
4. Body Armour cancels every Soldier hit of the combined roll; one window only.
5. Return Fire offered once; the defender may answer any firing gun that is a legal target.
6. A gun that moved, has an adjacent enemy, has no line of sight or is out of range cannot join; the command is refused, state unchanged.
7. Infantry and mortars cannot join.
8. Machine Gun Barrage: each gun adds its bonus die; a gun may cross fire with its first attack and fire alone with its second.
9. *As built:* dropped. Nothing can happen between declaring a ranged attack and its roll, so a partner cannot drop out. Replaced by a test that a one-order card cannot put two guns into a cross fire.
10. Card that forbids HQ from rolls: no HQ from the combined roll.
11. Same seed and same command list give the same result; a save taken mid-window round-trips.
12. Single `.attack` results are byte-identical to `main` for a fixed seed.
13. AI: prefers cross fire against an entrenched unit, separate fire against two weak units in the open.

## 5. Steps

| Step | Work | Done when |
|---|---|---|
| X1 | Engine: kind flag, command, partners, preview, declare/roll/finish, events, save fields | tests 1-12 pass, old suite unchanged |
| X2 | View model and battle view: chips, shift-click, live odds, lines to target | a cross fire can be played by mouse and by keyboard |
| X3 | Scene: multi-gun tracers, grouped dice tray, log line; How to Play entry | reads clearly at normal and fast speed, and with animations off |
| X4 | AI pass, test 13; docs (`RULES_IMPLEMENTATION.md` row to done with Q1-Q6, `ROADMAP.md`, `CLAUDE.md`) | AI uses it sensibly in the demo scenario |

Roughly one working session. Files touched: `Attacks.swift`, `GameEngine.swift`, `Model.swift`, `CombatCards.swift` (`PendingReaction`), `SimpleAI.swift`, `GameViewModel.swift`, `BattleView.swift`, `BattleScene.swift`, `HowToPlayView.swift`, new test file, docs.

## 6. Fit with the expansion branches

- Merge this **before** `expansion/tanks` and `expansion/french-army`: it is small and both touch `Attacks.swift`.
- Tanks: new tank kinds leave `canCrossFire` false, which is the printed rule; the tanks plan needs no other change.
- French Army: same machine gun rule, nothing extra.

## 7. Risks

- `AttackInProgress` and `PendingReaction` change shape: new fields are defaulted, and a decode test covers a 1.1 save.
- The reaction window code assumes one attacker in a few places (`Attacks.swift` near the `rangedRolled`/`rangedResolved` cases); each is to be audited in X1.
- Q1 and Q2 are readings, not print. If the owner has a ruling, they are one-line changes.
