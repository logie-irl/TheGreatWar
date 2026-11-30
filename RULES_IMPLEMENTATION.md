# Rules implementation status

## Sources checked (2026-11-29)
- **Primary: the base-game Rules & Scenarios PDF** (commandsandcolors.net downloads). Its extracted text confirmed: the 12×11 board; hexes cut by a section line belong to both sections; all movement before any battle; infantry, machine gun and mortar stats; the terrain table; Gaining Ground and Battle Fury; a 58-card command deck (40 section cards and 18 tactic cards); a 40-card combat deck with a default hand limit of 5.
- The Units, Terrain and reference-card PDFs did not extract cleanly. Use the rulebook instead.
- commandsandcolors.net/thegreatwar: the fan site's rules index. The article text could not be fetched, only the titles. The titles confirm a five-phase turn, HQ tokens, Reserve Artillery, Special Personnel, Combat Cards and Tactic Cards.
- A community rules summary (S. McDougall, v1.0, July 2015) and a rulebook digest on rulespal.com. Both are **secondary sources**, so every value below still needs checking against the PSC rulebook (Centenary Edition) and its errata.
- Nothing is copied from these sources: rules are re-expressed as data and code, and card names and text are original.

Legend: ✅ matches sources · ⚠ implemented, but uncertain or simplified · ❌ not yet implemented

## Turn sequence
| Rule | Status |
|---|---|
| Phases: play card → order → move → battle → end turn | ✅ Once any unit battles, no further movement is allowed that turn. Units can still be ordered when they battle; the order limit is still enforced |
| End of turn: discard the Command card and draw 1 | ✅ |
| End of turn: either draw a Combat card or take 2 HQ. You may also discard a Combat card for 1 HQ | ❌ Waits for Combat cards |
| A card that orders no units skips straight to end of turn | ✅ (the player simply ends the turn) |

## Command cards
| Rule | Status |
|---|---|
| Section cards: Recon 1, Probe 2, Attack 3, Assault all (per section); Recon in Force 1 per section; Forward 2 per section; Out Flanked 2 per flank | ✅ The 40 section cards use the real card names and ids, with paraphrased text. ⚠ Copies per card are **assumed**: Recon 2/4/2, Probe 4/5/4, Attack 3/4/3, Assault 2/1/2, Recon in Force 2, Forward 1, Out Flanked 1. Verify against a physical deck |
| Recon: draw two, keep one (unless a medal was taken this turn) | ❌ |
| Tactic cards (18): Artillery Bombard ×2, Big Show, Counter Attack ×2, Direct From HQ ×3, Infantry Assault ×3, Replacements, Rush & Rotation, Strike First, Storm of Fire ×3, Whistles & Bugle Calls | ❌ Each needs its own engine support. Not yet in the deck |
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
| Gaining Ground: optional advance after a close combat that empties the defender's hex. Not machine guns or mortars. Not a unit that moved this turn into a move-stopping hex | ✅ An "Advance / Hold" prompt; the offer lapses if you do anything else. ⚠ We read "units that stop on terrain that ends their movement" as "moved into such a hex this turn" |
| Battle Fury: after gaining ground, infantry may make one bonus close combat | ✅ One per turn. A Battle Fury attack can gain ground again, but without a second Fury (⚠ check) |
| Battle back | ⚠ Sources mention it only as a Combat card effect. Not implemented |

## Machine guns and mortars
| Rule | Status |
|---|---|
| Machine gun: move 1 and no battle that turn. Range 5: 3 dice at range 2–3, 1 die at range 4–5, 3 in close combat. Needs LOS | ✅ ⚠ Strength 4 (weapon + 3 crew) assumed from the figure count |
| Mortar: move 1 and no battle that turn. Range 6: 2 dice at range 2–4, 1 die at range 5–6, 3 in close combat. **No LOS needed** | ✅ |
| Machine Gun Cross Fire: machine guns ordered together combine dice on one target | ❌ |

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
| Wire | stops | soldier units −1 die | n/a | n/a | clear | ⚠ Penalty currently applies only on entry; the rulebook implies it applies while in wire. Clearing wire instead of battling: ❌ |
| Mine crater | stops; must stop again on exit | n/a | 1 soldier, 1 flag | same | clear | ❌ not yet a terrain type |
| Communication trench, Bunker, Road | — | — | — | — | — | ⚠ **Custom, not base-game terrain.** Kept for the editor. Comm. trench = trench, bunker = heavy cover |

Rulebook confirms forest and buildings: −1 die on the turn of entry, none if the unit was already there. Scenario-only terrain: sunken lane (ignores 1 soldier and 1 flag), fortified building (ignores 2 soldiers and 2 flags).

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
| Board orientation: armies on the top and bottom edges; each player's left/right sectors seen from their own side | ✅ |

## Victory
| Rule | Status |
|---|---|
| 1 medal per unit eliminated. First to the scenario target wins immediately | ✅ |
| Objective medals: temporary (lost when the hex is vacated) or permanent; claimable by one side or by either | ✅ Re-checked after every command. Reaching the medal target through an objective wins immediately |

## Combat cards and HQ (`CombatCards.swift`)
Source: the fan-site page "Combat Cards: Phase of Play and Effect" (28 cards, 39 copies) and the rulebook's HQ section. Twelve cards are implemented (20 copies). The rest need systems that don't exist yet (artillery, tanks, wire, special personnel).

| Rule | Implementation |
|---|---|
| One shared deck; discards reshuffle when it runs out | `combatDeck`, `combatDiscard`, `drawCombatCard` |
| Hand limit 5 | `MatchRules.combatHandLimit` |
| One card on your own turn, one on the opponent's | `combatPlayedOnOwnTurn`, `combatPlayedOnEnemyTurn` |
| End of turn: draw 1 card or take 2 HQ | `.endTurnChoosing(EndTurnChoice)`; `.endTurn` = draw if there is room, else HQ |
| Turn in 1 card for 1 HQ if no card was played this turn | `EndTurnChoice.turnInCardID` |
| HQ from HQ dice faces | unchanged |
| Common pool limit on HQ tokens | ⚠ not modelled |

| Card | Copies | HQ ⚠ | Timing | Effect as implemented |
|---|---|---|---|---|
| Machine Gun Barrage | 3 | 2 | with command card | Your machine guns roll +1 die and may attack twice; they may not move |
| Mortar Barrage | 2 | 2 | with command card | Your mortars roll +1 die and may make a second, ranged, attack |
| Messenger Pigeons | 1 | 2 | with a single-section card | 1 extra unit in each other section |
| Gas Attack | 1 | 2 | with command card | Your ranged fire this turn: the target can't ignore flags |
| Three on a Match | 1 | 1 | with command card | 1 die at any enemy unit; Soldier/Burst = 1 hit |
| Physician | 1 | 0 + 1 per figure | with command card | Restore 1 figure per HQ spent |
| Stretcher Bearer | 1 | 3 | with command card | Remove any unit; no medal |
| Hand Grenade | 1 | 1 | with your close combat | +2 dice |
| Lice | 1 | 1 | with your attack | Target can't ignore flags |
| Butt & Bayonet | 5 | 1 | reaction to enemy close combat | If the unit is still in its hex, battle back with +1 die |
| Return Fire | 2 | 1 | reaction to enemy ranged fire | If the unit is still in its hex and not adjacent to an enemy, fire back with +2 dice |
| Improved Logistics | 1 | 0 | end of turn | Take 4 HQ instead of 2 |

⚠ **HQ costs are placeholders.** The sources checked don't list them. ⚠ Butt & Bayonet and Return Fire are offered whenever the defender holds the card, can pay, and stayed in its hex. Whether the published card also requires the unit to have taken no hits is not verified.

## Expansion notes (for later phases)
- **French Army (Exp. 2):** infantry are 4-figure units; MG and mortar teams are 1 weapon plus 3 crew; adds Bombers and other Special Personnel; reserve artillery tokens at strength 2/3 and 4/5 (strength caps HQ spent on targeting dice); bunkers are permanent, stronger than trenches, and adjacent bunkers form a fort; fortified-position/wire markers; French/German medals, including medals placed on the map for objectives. A component list is not a rules source, so verify each item before implementing it.
- **Saint Chamond tank:** moves up to 2 with a bog-down check per hex. Dice 4 adjacent, then 3/2/1/1 at range 2–5. Deadly hits at ranges 2–3. Always ignores 1 flag. Worth 2 medals. Can join an MG barrage card but not crossfire. Implies `UnitTypeDef` needs a per-unit medal value, flags ignored, Deadly-at-range bands and a movement check.

## Not yet implemented
The remaining 16 combat cards, Machine Gun Cross Fire, wire clearing, tactic cards, reserve and off-board artillery (targeting dice bought with HQ, template, bull's-eyes on doubles), No-Man's-Land shelling at setup, special personnel and Bombers, tanks.
