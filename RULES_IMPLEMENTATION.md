# Rules implementation status

## Sources (re-checked 2026-11-30)
- **Primary: the base-game rulebook PDF supplied by the owner** (52 pages, April 2015 printing, 16 scenarios on pp. 35–51). Every rule below marked ✅ was checked against it.
- Earlier secondary sources (a community summary, a rulebook digest, the fan site's combat-card list and Combat Dice FAQ) are kept only where the rulebook is silent; those rows are marked ⚠.
- Nothing is copied: rules are re-expressed as data and code; card and rules text in the app is paraphrased.

Legend: ✅ matches the rulebook · ⚠ implemented, but uncertain or simplified · ❌ not yet implemented

## Board
| Rule | Status |
|---|---|
| 12×11 board, Germans at the top in every book scenario | ✅ |
| Offset rows end in half-hexes: no unit may enter, retreat onto or see through them | ✅ Odd rows have 11 playable hexes (`BattleMap.rowLength`) |
| Section lines: between hexes 3/4 and 7/8 of the full rows, through hexes 3 and 7 of the offset rows (those hexes belong to two sections) | ✅ Measured from the scenario maps (`Sector.contains`) |
| The top player's left section is the bottom player's right | ✅ |

## Turn sequence
| Rule | Status |
|---|---|
| Play card → order → move → battle → end turn; no movement once battle begins | ✅ Battle begins with the first unit combat or the reserve artillery (`battleStarted`) |
| One shared command deck and discard pile | ✅ (was one deck per side before 2026-11-30) |
| End of turn: discard the command card, draw a new one, then draw a combat card or take 2 HQ; turn in one combat card for 1 HQ if none was played | ✅ |
| Recon cards: draw two, keep one (only one if a Time Pressure medal is taken) | ✅ `pendingReconDraw`, `.keepCommandCard` |
| Starting assets per side: command cards, combat cards, HQ, reserve artillery strength | ✅ `SideAssets` |

## Command cards
| Rule | Status |
|---|---|
| Section cards: Recon/Probe/Attack 1/2/3, Assault all, Recon in Force, Forward, Out Flanked | ✅ ⚠ Copies per card are assumed (verify against the deck) |
| Assault and Forward order battlefield units only (not the reserve artillery) | ✅ |
| Tactic cards (18): Artillery Bombard ×2, Big Show, Counter Attack ×2, Direct From HQ ×3, Infantry Assault ×3, Replacements, Rush & Rotation, Strike First, Storm of Fire ×3, Whistles & Bugle Calls | ❌ Not in the deck yet: the deck is the 40 section cards. **This is the largest remaining gap for "matches the book"** |

## Battle dice and combat
| Rule | Status |
|---|---|
| Faces: 2 Soldier, Burst, HQ, Flag, Deadly | ✅ |
| Ranged: Soldier and Burst hit; close combat also Deadly | ✅ |
| HQ symbol: +1 HQ when targeting a unit (not wire) | ✅ ⚠ The common HQ pool limit is not modelled |
| Flags retreat 1 hex each toward the own baseline, never sideways; blocked = 1 figure lost | ✅ ⚠ The owner should choose between the two retreat hexes; chosen automatically (best cover) |
| Bolster morale: terrain lets a unit ignore flags | ✅ (always applied; the rule allows accepting a flag voluntarily) |
| Gaining Ground after a successful close combat (not MG/mortar, not after moving into stop terrain) | ✅ |
| Bonus close combat only with the **Battle Fury** combat card | ✅ Fixed 2026-11-30: it used to be automatic |
| Machine Gun Cross Fire | ❌ |

## Units
| Unit | Rule | Status |
|---|---|---|
| Infantry | 4 figures; move 1 + battle or 2; close 3, ranged 2/1/1 | ✅ |
| Machine gun | 4 figures (gun last); move 1, no battle after moving; ranged 3/3/1/1 at range 2–5 | ✅ |
| Mortar | 4 figures; move 1, no battle after moving; 2/2/2/1/1 at range 2–6; no LOS needed | ✅ |
| Special Personnel Bomber | Infantry only; +1 die in close combat; Deadly also hits at range 2; does not count for losses; falls with the unit | ✅ `BattleUnit.bomber` |
| Reserve artillery | See below | ✅ |

## Reserve artillery (rulebook pp. 21–23)
| Rule | Status |
|---|---|
| Ordered with one order of a section card (target hex in that section), or by Artillery Bombard | ✅ section cards · ❌ Artillery Bombard (tactic card) |
| Always the first to battle; no range or LOS limit; any hex | ✅ |
| Spend up to *strength* HQ, 1 targeting die each | ✅ |
| Template: target hex plus 1–6 clockwise, arrow toward the enemy baseline | ✅ `templateHexes` |
| Matching targeting dice are also On Target; On Target hits on Burst, Deadly and Soldiers after terrain; surrounding hexes on Burst and Soldiers after terrain | ✅ |
| Three or more matching: shell crater on the target (not on rubble or a mine crater; buildings become rubble; wire flips to a crater), all terrain protection ignored | ✅ |
| Burst on a wire hex removes the wire | ✅ |
| Hits on any unit in the hexes (including your own) | ✅ ⚠ The rulebook does not mention friendly fire either way; the medal goes to the victim's opponent |
| Observation Advantage (scenarios 4–7, 15): first targeting die free | ✅ |

## Terrain (rulebook pp. 30–34)
| Terrain | Movement | Battling from it | Protection (ranged / close) | LOS | Status |
|---|---|---|---|---|---|
| Countryside | free | — | none | clear | ✅ |
| Forest | stop | −1 die the turn it is entered | 1 soldier / 1 soldier | blocks | ✅ |
| Buildings | stop | −1 die the turn it is entered | 1 soldier + 1 flag | blocks | ✅ |
| Building rubble | stop | — | 1 soldier + 1 flag | blocks | ✅ |
| Hill | free | — | 1 soldier (none in close combat from an adjacent hill) | blocks sight past it unless firer and target are both on hills | ✅ |
| Trench | free | — | 2+2 ranged, 1+1 close | clear (units block) | ✅ |
| Shell crater (token) | free (tile rules) | — | 1 soldier + 1 flag | clear | ✅ |
| Mine crater | stop on entering; stop on the first hex after leaving | — | 1 soldier + 1 flag | clear | ✅ |
| Wire (token) | stop | −1 die for any unit battling from it; infantry may remove it instead of battling; mortar Bursts remove it | none | clear | ✅ |
| Sunken lane (scenario 8) | free | — | 1 soldier + 1 flag | clear | ✅ |
| Fortified buildings (scenarios 9–11) | stop | −1 die the turn it is entered | 2 soldiers + 2 flags | blocks | ✅ |
| Communication trench, Bunker, Road | — | — | — | — | ⚠ Custom (not base game), kept for the editor |

## No-Man's-Land shelling (p. 9)
✅ The named player rolls one targeting die per step along each marked row, starting with the row nearest the enemy; craters only on countryside; wire becomes a crater; hexes with units or terrain are counted but not cratered.

## Victory medals (pp. 19–20)
| Objective type | Status |
|---|---|
| 1 medal per unit eliminated (last figure) | ✅ |
| Temporary / Start Turn Temporary (single hex or group) | ✅ `MedalObjective` kind `temporary`, timing `immediate` / `startOfTurn` |
| Turn Start Temporary Majority (group) | ✅ `majority` (absolute majority = more hexes than the opponent) |
| Permanent / Turn Start Permanent | ✅ |
| Line chains ("second line, provided the first is also held") | ✅ `requires` |
| Breakthrough: exit from the enemy baseline (counts as one hex of movement) | ✅ `.exitBattlefield` ⚠ Rush & Rotation exclusion waits for tactic cards |
| Time Pressure: after a Recon card, a medal instead of the second card (not the winning medal) | ✅ `.takeTimePressureMedal` |

## Combat cards
Twelve of the rulebook's combat cards plus Battle Fury are implemented (22 cards in the deck). ⚠ **HQ costs and copy counts are placeholders**: the rulebook lists each card's phase of play but not its cost.

| Card | Phase (rulebook p. 25–27) | As implemented |
|---|---|---|
| Machine Gun Barrage, Mortar Barrage | with the command card | +1 die and a second attack; barraging MGs don't move |
| Messenger Pigeons | with the command card | 1 extra unit in each other section with a single-section card |
| Gas Attack | with the command card | ranged targets cannot ignore flags |
| Three on a Match, Physician, Stretcher Bearer | before ordering units | sniper die / recover figures for HQ / remove a unit, no medal |
| Hand Grenade | declaring a close combat | +2 dice |
| Lice | before your combat roll | target cannot ignore flags |
| Butt & Bayonet | after the enemy's close combat | battle back +1 die; that unit cannot gain ground |
| Return Fire | after the enemy's ranged combat | fire back +2 dice |
| Improved Logistics | end of turn, taking HQ | 4 HQ instead of 2 |
| Battle Fury | after a successful close combat | gain ground and close combat once more |
| Advance Over The Top, Box Barrage, Counter Intelligence, Combat Card Espionage, Mata Hari Spy, Trench Raid, Reposition, Short Supply, Tactician, Body Armour, Hold at All Costs, Lost Messenger, Shell Shortage, Surprise Ambush, Trench Foot, Wire Cutters | various | ❌ |

## Rulebook scenarios
All 16 scenarios are transcribed hex by hex (terrain, wire, craters, units and Bombers, objectives, starting assets, No-Man's-Land rows, special rules) into local JSON files (`LocalContent/Scenarios`, not committed). Read-offs that needed judgement:
- ⚠ Scenario 5: hexes (8,4) and (9,4) read as building rubble.
- ⚠ Scenario 6: the Redoubt majority group read as every trench hex in rows 2–6 (the Germans hold the majority at the start, as the notes say).
- ⚠ Scenario 9: building medals include Ovillers; only La Boisselle is fortified.
- ⚠ Scenario 14: the text says Hill 145 has 8 hill hexes; the map shows 7, which is what is used.
- Front/second/third lines are the trench rows labelled on each map.

What still keeps the scenarios from matching the box exactly: the 18 tactic cards (the deck has only section cards), the 16 missing combat cards, real combat-card HQ costs, Machine Gun Cross Fire, and the player choosing retreat hexes.
