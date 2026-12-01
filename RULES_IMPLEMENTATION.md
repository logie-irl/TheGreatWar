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
| End of turn: discard the command card, draw a new one, then draw a combat card or take 2 HQ; turn in one combat card for 1 HQ if none was played. Recon Left/Centre/Right: draw two, keep one. Strike First's player draws first | ✅ |
| Recon cards: draw two, keep one (only one if a Time Pressure medal is taken) | ✅ `pendingReconDraw`, `.keepCommandCard` |
| Starting assets per side: command cards, combat cards, HQ, reserve artillery strength | ✅ `SideAssets` |

## Command cards
| Rule | Status |
|---|---|
| Section cards: Recon/Probe/Attack 1/2/3, Assault all, Recon in Force, Forward, Out Flanked | ✅ Copies per title follow the owner's inventory (40 section cards) |
| Assault and Forward order battlefield units only (not the reserve artillery) | ✅ |
| Tactic cards (18 copies, 10 titles): Artillery Bombard ×2, Big Show, Counter Attack ×2, Direct From HQ ×3, Infantry Assault ×3, Replacements, Rush & Rotation, Strike First, Storm of Fire ×3, Whistles & Bugle Calls | ✅ 2026-11-30. The deck is the full 58 cards (40 section + 18 tactic). Orders are tracked as allowances (`Orders.swift`); a unit on a section line counts once, for either section |

## Battle dice and combat
| Rule | Status |
|---|---|
| Faces: 2 Soldier, Burst, HQ, Flag, Deadly | ✅ |
| Ranged: Soldier and Burst hit; close combat also Deadly | ✅ |
| HQ symbol: +1 HQ when targeting a unit (not wire) | ✅ |
| Common HQ pool: 30 tokens shared by both sides; nothing is gained from an empty pool | ✅ 2026-12-01 (`GameEngine.hqPool`, from the owner's box contents) |
| Flags retreat 1 hex each toward the own baseline, never sideways; blocked = 1 figure lost | ✅ The unit falls back to the hex with the better cover; when two were open its owner may then take the other (`RetreatChoice`, `.switchRetreat`), until the next command. ⚠ With two or more flags only the last step can be swapped |
| Bolster morale: terrain lets a unit ignore flags | ✅ (always applied; the rule allows accepting a flag voluntarily) |
| Gaining Ground after a successful close combat (not MG/mortar, not after moving into stop terrain) | ✅ |
| Bonus close combat only with the **Battle Fury** combat card | ✅ Fixed 2026-11-30: it used to be automatic |
| Machine Gun Cross Fire: two or more ordered machine guns, one target, each gun's dice added and rolled once | ✅ 2026-12-01. ⚠ Readings the rulebook does not spell out: the target's ignored Soldiers and Flags count once against the whole roll; Return Fire answers the first firing gun the defender can legally hit (the lead gun when it can); a barraging gun may put either of its two attacks into a cross fire. Tanks may not cross fire (Tanks expansion). |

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
| Ordered with one order of a section card (target hex in that section), or by Artillery Bombard | ✅ section cards · ✅ Artillery Bombard (two attacks, HQ paid for the larger one only) |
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
| Communication trench, Road | — | — | — | — | ⚠ Custom (not base game), kept for the editor |
| Fordable waterway (Tanks) | soldiers stop; tanks and field guns may not enter | a unit in it may not battle | none | clear | ✅ 2026-12-01. ⚠ Artillery does not damage a bridge |
| Impassable waterway, bridge, footbridge (Tanks) | no entry / free / soldiers only | — | none | clear | ✅ 2026-12-01 |
| Church (French Army) | stop | −1 die the turn it is entered | 1 soldier + 2 flags | blocks | ✅ 2026-12-01 |
| Bunker (French Army) | stop | −1 die the turn it is entered | 2 soldiers ranged, 1 close, every flag | blocks | ✅ 2026-12-01 |
| Stream (French Army scenarios 45, 46, 48) | soldiers stop; tanks and field guns may not enter | — | none | clear | ✅ 2026-12-01 |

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
| Breakthrough: exit from the enemy baseline (counts as one hex of movement) | ✅ `.exitBattlefield` ✅ not allowed under Rush & Rotation or Storm of Fire |
| Time Pressure: after a Recon card, a medal instead of the second card (not the winning medal) | ✅ `.takeTimePressureMedal` |

## Combat cards
All 29 titles (40 cards) are in the deck, from the owner's inventory of the PSC base game (2026-11-30). Costs and copies are checked by `DeckTests`. Rules text on the cards is our own paraphrase.

| Rule | Status |
|---|---|
| One shared deck and discard pile; hand limit 5 (scenario may override with `combatHandLimit`); reshuffle own discards when empty | ✅ |
| One combat card per player per turn (active player and defender each); Counter Intelligence lets the recovered card be played as well | ✅ |
| HQ must be held when the card is committed and is spent once; Lost Messenger returns the opponent's combat card unpaid | ✅ |
| Reaction windows pause play for Play / Pass at the real decision point: enemy Command card (Hold at All Costs, Lost Messenger), close combat declared (Surprise Ambush, and the Strike First command card), unit moved (Trench Foot), ranged roll (Body Armour), after close combat (Butt & Bayonet), after ranged fire (Return Fire), artillery declared (Shell Shortage) | ✅ `PendingReaction.Window` |
| Conflicting flag effects: the later card wins (Gas Attack → Hold at All Costs → Lice) | ✅ |
| End of turn: optional turn-in for 1 HQ if no card was played; then draw 1 card or take 2 HQ (4 with Improved Logistics); a defender does not draw after reacting | ✅ |
| **Three on a Match**: 1 HQ, one enemy soldier unit (not a tank), 1 die, a Soldier or Burst scores 1 hit | ✅ Read from the owner's card, 2026-12-01 |

Card timings were checked on 2026-12-01 against the phase-of-play reference sheet the owner supplied: all 29 titles sit in the windows it lists. Two details it adds are now enforced: a barraging machine gun, or a trench raider, that is driven back by the unit it attacked may not battle (again) that turn; the raider may still stay or go back to its starting hex if that is empty.

Interpretations to confirm against the printed cards (documented, not invented silently):
- The window to answer a Command card opens when the active player makes their first card play or order, so a combat card committed "with Command" is already on the table (this is what lets Lost Messenger return it).
- Hold at All Costs overrides Gas Attack and Box Barrage flags (it is played later); Lice, played later still, overrides Hold at All Costs.
- Body Armour is offered only when the ranged roll actually scored Soldier hits.
- Battle Fury applies to units that can gain ground (infantry).
- Trench Raid: the raider ignores terrain that would stop it and the die lost for entering it; it may return to its starting hex any time after its combat, if that hex is empty.
- Mata Hari Spy: the victim draws two cards instead of one at the end of their own turns until back to their starting hand size.
- Short Supply with a single legal baseline hex moves the unit there without asking.
- Counter Attack copies the opponent's card as it was resolved (including a Tactician change), mirrored left/right.
- Strike First can be played as a turn's Command card only when no other card can be (it then orders nothing).

## Rulebook scenarios
All 16 scenarios are transcribed hex by hex (terrain, wire, craters, units and Bombers, objectives, starting assets, No-Man's-Land rows, special rules) into local JSON files (`LocalContent/Scenarios`, not committed). Read-offs that needed judgement:
- ⚠ Scenario 5: hexes (8,4) and (9,4) read as building rubble.
- ⚠ Scenario 6: the Redoubt majority group read as every trench hex in rows 2–6 (the Germans hold the majority at the start, as the notes say).
- ⚠ Scenario 9: building medals include Ovillers; only La Boisselle is fortified.
- ⚠ Scenario 14: the text says Hill 145 has 8 hill hexes; the map shows 7, which is what is used.
- Front/second/third lines are the trench rows labelled on each map.

### Expansion scenarios (2026-12-01)
Scenarios 19 to 40 (Tanks) and 41 to 58 (French Army) are transcribed the same way. What each expansion adds to the engine, and every reading or shortcut taken in a scenario, is listed in the Status sections of `docs/expansions/tanks-plan.md` and `docs/expansions/french-army-plan.md`; each scenario also says so in its own special rules.
- Schneider and Saint-Chamond tanks use their published unit specifications (the rulebook itself prints none).
- Engineer, Spotter and Forward Observer abilities are in (see the French Army plan); ⚠ bridge repair is not.

Nothing in the base game is known to differ from the box now; the open items are in the two expansion plans.
