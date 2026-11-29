# Rules implementation status

## Sources checked (2026-11-29)
- commandsandcolors.net/thegreatwar: the fan site's rules index. The article text could not be fetched, only the titles. The titles confirm a five-phase turn, HQ tokens, Reserve Artillery, Special Personnel, Combat Cards and Tactic Cards.
- A community rules summary (S. McDougall, v1.0, July 2015) and a rulebook digest on rulespal.com. Both are **secondary sources**, so every value below still needs checking against the PSC rulebook (Centenary Edition) and its errata.
- Nothing is copied from these sources: rules are re-expressed as data and code, and card names and text are original.

Legend: ✅ matches sources · ⚠ implemented, but uncertain or simplified · ❌ not yet implemented

## Turn sequence
| Rule | Status |
|---|---|
| Phases: play card → order → move → battle → end turn | ⚠ The engine lets you order, move and battle **per unit** in any order. The sources say all movement must finish before any combat. Planned for Phase 2 as an explicit phase gate (it affects AI and UI flow). |
| End of turn: discard the Command card and draw 1 | ✅ |
| End of turn: either draw a Combat card or take 2 HQ. You may also discard a Combat card for 1 HQ | ❌ Waits for Combat cards |
| A card that orders no units skips straight to end of turn | ✅ (the player simply ends the turn) |

## Command cards
| Rule | Status |
|---|---|
| Section cards order 1, 2, 3 or all units in one section | ✅ Original placeholder deck with that structure (4 kinds × 3 sections) plus an "any sector" card |
| Tactic cards (18 in the base game) | ❌ |
| Some cards have an HQ cost | ⚠ The secondary sources disagree. Not implemented |
| Section boundaries and hexes that belong to two sections | ⚠ Columns 0–4, 3–8 and 7–11 on a 12-wide map. Check the official board's section lines |

## Battle dice
| Rule | Status |
|---|---|
| Six faces: 2 Soldier, Burst, HQ, Flag, Deadly | ✅ |
| Ranged fire: Soldier and Burst hit | ✅ Confirmed by the designer in the site's Combat Dice FAQ (updated May 2023): each Soldier and each Burst scores 1 hit |
| Close combat: Soldier, Burst and Deadly hit | ✅ (one digest describes Deadly as an extra hit, which means the same thing) |
| Each HQ symbol gives 1 HQ token from the pool | ✅ No pool limit yet (⚠ the pool can run out in the real game) |
| Each Flag retreats the unit 1 hex | ✅ |
| Deadly also counts in other cases (artillery bull's-eye, Bombers) | ❌ |

## Infantry
| Rule | Status |
|---|---|
| 4 figures. Casualties do not reduce dice | ✅ |
| Move 1 and battle, or move 2 and not battle | ✅ |
| Close combat 3 dice. Ranged 2 / 1 / 1 at range 2 / 3 / 4 | ✅ |
| A unit adjacent to an enemy must close-combat and cannot fire at range | ✅ |
| Take Ground and Battle Fury after a successful close combat | ❌ Needs a UI choice |
| Battle back | ⚠ Sources mention it only as a Combat card effect. Not implemented |

## Terrain (`Terrain.rules`)
| Terrain | Movement | Attacker | Ranged: defender ignores | Close: defender ignores | LOS | Status |
|---|---|---|---|---|---|---|
| Countryside | free | n/a | n/a | n/a | clear | ✅ |
| Forest | stops | −1 die after entering | 1 soldier | 1 soldier | blocks | ✅ |
| Buildings | stops | −1 die after entering | 1 soldier, 1 flag | same | blocks | ✅ |
| Building rubble | stops | n/a | 1 soldier, 1 flag | same | blocks | ✅ |
| Hill | free | n/a | 1 soldier | 1 soldier (none if attacker also on a hill) | ⚠ elevation LOS not modelled | ⚠ |
| Trench | free | n/a | 2 soldiers, 2 flags | 1 soldier, 1 flag | clear | ✅ |
| Shell crater | free | n/a | 1 soldier, 1 flag | same | clear | ✅ |
| Wire | stops | −1 die after entering | n/a | n/a | clear | ⚠ Infantry may clear wire instead of battling: ❌ |
| Mine crater | stops; must stop again on exit | n/a | 1 soldier, 1 flag | same | clear | ❌ not yet a terrain type |
| Communication trench, Bunker, Road | — | — | — | — | — | ⚠ **Custom, not base-game terrain.** Kept for the editor. Comm. trench = trench, bunker = heavy cover |

⚠ "−1 die after entering" is our reading of "may still battle with 1 fewer die" (the penalty applies on the turn the unit enters). Verify.

## Line of sight
| Rule | Status |
|---|---|
| Any unit in an intermediate hex blocks LOS | ✅ |
| Terrain in the firer's or target's own hex never blocks | ✅ |
| Forest, buildings and rubble block when they lie between firer and target | ✅ |
| Lines running exactly along a hex edge | ⚠ The engine nudges the line to one side. Official rule unknown |
| Mortars and off-board artillery ignore LOS | ❌ (units not yet implemented) |

## Retreats
| Rule | Status |
|---|---|
| 1 hex per flag towards your own side, never sideways | ✅ |
| Terrain doesn't slow retreats. Units and the board edge block them | ✅ |
| 1 figure lost per hex that cannot be retreated | ✅ |
| The owner chooses between the available hexes | ⚠ Picked automatically (best cover, then the row nearer the centre) |
| Bolster Morale | ❌ |
| Board orientation: our armies face each other left↔right, not top↔bottom | ⚠ Presentation choice. Rules are the same |

## Victory
| Rule | Status |
|---|---|
| 1 medal per unit eliminated. First to the scenario target wins immediately | ✅ |
| Objective medals (temporary and permanent) | ❌ |

## Expansion notes (for later phases)
- **French Army (Exp. 2):** infantry are 4-figure units; MG and mortar teams are 1 weapon plus 3 crew; adds Bombers and other Special Personnel; reserve artillery tokens at strength 2/3 and 4/5 (strength caps HQ spent on targeting dice); bunkers are permanent, stronger than trenches, and adjacent bunkers form a fort; fortified-position/wire markers; French/German medals, including medals placed on the map for objectives. A component list is not a rules source, so verify each item before implementing it.
- **Saint Chamond tank:** moves up to 2 with a bog-down check per hex. Dice 4 adjacent, then 3/2/1/1 at range 2–5. Deadly hits at ranges 2–3. Always ignores 1 flag. Worth 2 medals. Can join an MG barrage card but not crossfire. Implies `UnitTypeDef` needs a per-unit medal value, flags ignored, Deadly-at-range bands and a movement check.

## Not yet implemented
Combat cards (hand limit 5, at most 1 per turn, played in the phase printed on the card), HQ spending, machine guns (range 5: 3/3/1/1 at ranges 2–5, move 1 and no fire, crossfire), mortars (range 6, no LOS needed), reserve and off-board artillery (targeting dice bought with HQ, template, bull's-eyes on doubles), No-Man's-Land shelling at setup, special personnel and Bombers, tanks.
