# The French Army Expansion: implementation plan

Branch `expansion/french-army`, created from `main` at `13afad8` (release 1.1), the same commit as `expansion/tanks`. Planning only: no gameplay code is on this branch yet. This branch must build, and its non-tank scenarios must run, whether or not Tanks has merged.

## Status (2026-12-01)

Built on top of `expansion/tanks`. **F1 is written**: the engine half compiled on the Mac with 153 tests passing; the presentation half and Scenario 42 followed and are awaiting their first build.

Done:

- `Specialists.swift`: `Specialist` (Bomber, Elite, Engineer, Flame-thrower, Heavy Weapons Loader, Light Machine Gun, Marksman, Officer, Spotter) and `Nation`. `BattleUnit.specialist` replaces the Bomber flag; old saves and scenario files still load.
- In play: Officer, Elite, Flame-thrower, Light Machine Gun (with cross fire), Marksman, Heavy Weapons Loader; the casualty check (Bombers included); additional personnel chosen at set-up by players and the AI (`BomberPlacement.allowed`, `.placeSpecialist`); fortified position tokens; a nation per seat with French unit names.
- Presentation: horizon-blue uniforms with the Adrian helmet from 1915 (dark blue, red trousers and kepi in 1914), tricolour, French blue for banners and frames, an original French victory call, a figure and marker for each specialist, the set-up chooser, the unit panel row.
- Scenario 42 (Beaumont) transcribed into `LocalContent/Scenarios/`.

Scenario book (2026-12-01, written without a compiler, first build still to come):

- Terrain: church (`C`: a building whose garrison may ignore 2 Flags), bunker (`k`: 2 Soldiers at range, 1 in close combat, every Flag, blocks sight), stream (`S`: ford and stop, no cover, but the unit may still battle).
- `MedalObjective.Kind.perUnit`: a medal for each of the side's units on the group's hexes, counted at the start of its turn and lost as each unit leaves (`GameState.objectiveCounts`, `GameState.objectiveMedals`).
- `TankModel.schneider` ([3]-3-2-1, Deadly sides at 2 hexes) and `.saintChamond` ([4]-3-2-1-1, Deadly sides at 2 and 3 hexes): both 1 token, a bog die on every hex, no free recovery die, may join a Machine Gun Barrage. The rulebook deploys them without printing figures; these are the published unit specifications the owner supplied on 2026-12-01.
- Scenarios 41 and 43 to 58 transcribed into `LocalContent/Scenarios/` by `~/scen/gen_french.py` (cloud workspace, not in the repo). The French maps have no text layer: units and terrain were both read by eye from 200 dpi images.
- `Tests/GameCoreTests/FrenchScenarioTests.swift`: 4 tests.

Readings and shortcuts in those scenarios (each is stated in the scenario's own special rules): Fort Douaumont is taken as five bunker hexes in scenario 44, where two are hidden under counters; four village buildings are used in scenario 47 where the text says five; scenario 50 uses the ordinary roll for first player and shells two fixed rows; scenario 52's shelling does not turn trenches and bunkers into craters; in scenario 54 the battery medals go to the first French unit on either battery hex.

Engineer, Spotter and Forward Observer (2026-12-01, uncompiled when written):

- Engineer with infantry: wire is removed as the unit enters it (`performMove`), so it battles at full effect; `Command.fortify(unitID:hex:)` places a fortified position on its own or an adjacent hex for 2 HQ in place of moving and battling (`fortifyHexes`, no enemy adjacent). Engineer with a tank: 1 more recovery die.
- Spotter with a mortar: a ranged hit that leaves the target in its hex places a range marker (`GameState.rangeMarks`, `isRanged`); any mortar then rolls 1 more die at that unit and Deadly sides hit, until it leaves the hex.
- Spotter with infantry is a Forward Observer: the reserve artillery's first targeting die is free against an enemy unit it can see within 5 hexes (`forwardObserverSees`, applied when the shot is fired).
- ⚠ Not done: an Engineer repairing a damaged bridge (damaged bridges are entered as fords); the fortify action's "placement restrictions" are not spelled out in the rulebook, so water and wire hexes and enemy-held hexes are excluded; the artillery panel does not show the Forward Observer's free die before the shot (the HQ is simply not charged); the AI does not fortify.

Not done: the optional personnel table for earlier scenarios.

Settled: the brown mound tiles on the Verdun maps are hills (scenario 43's text counts ten hill hexes for Hill 344 and ten are drawn). Still to check against the book: on the Beaumont map the church is entered as an ordinary building; the casualty check is also made for figures lost to a blocked retreat and to artillery.

## 1. Sources

| Source | Edition | Used for |
|---|---|---|
| *The French Army Expansion, Rules & Scenarios* (owner's PDF, `TGW-Rulebook-Exp2.pdf`) | PDF dated 17 January 2018, 36 numbered pages | All rules and scenarios below. Page numbers are the booklet's own. |
| *Tank Expansion, Rules & Scenarios* (`TGW-Rulebook-Exp1.pdf`) | PDF dated 19 November 2015 | Field artillery (p. 16) and tank rules needed by scenarios 54–58; the first printing of the special-personnel rule update (p. 17). |
| Base rulebook | April 2015 printing | Unchanged base rules; Bomber (the first special personnel figure). |

The scenarios are printed in the rulebook; there is no separate booklet. As for the base game, layouts go in `LocalContent/Scenarios/` (git-ignored) and wording in the app is paraphrased.

### Missing or unclear source material

| # | Gap | Effect |
|---|---|---|
| G1 | **French tank specifications are in neither rulebook.** Scenarios 55–58 deploy Schneider tanks, with Saint-Chamond as a substitute (pp. 33–36), but no strength, movement, dice, recovery or medal values are printed for either. | Scenarios 55–58 cannot be completed from the supplied sources. Needed: the PSC French tank reference sheet or pack rules. |
| G2 | Scenario 44 says the Fort Douaumont artillery detachment "is represented by a heavy mortar unit" (p. 22). No unit of that name is defined. | Proposed reading: a mortar team with the Heavy Weapon Loader figure (p. 10). To be confirmed by the owner. |
| G3 | The two **Special Personnel and Terrain Summary Sheets** (p. 2) were not supplied. | Rulebook pages used instead; could not be cross-checked. |
| G4 | The map symbols for pre-assigned special personnel are small labels on the map images (for example "OFFICER", "FLAME", "ELITE", "LTMG"). A mortar or machine-gun marker with a white dot cannot be told apart from text alone (loader or spotter). | Read off at 300 dpi when each map is transcribed; recorded per scenario as "assigned on map". |
| G5 | The **Engineer's bridge repair** needs the bridge and damaged bridge, which are only in the Tanks rulebook (p. 19). | That one Engineer action is available only with Tanks. Fortifying and wire clearing work without it. |
| G6 | **Machine Gun Cross Fire** (restated on p. 8) is still not implemented in the base game. The Light Machine Gun figure "may cross fire with other units with machine guns" (p. 11). | Cross Fire becomes a prerequisite for the Light Machine Gun's second ability. Planned in F2. |
| G7 | The printed card faces are not available. Whether a card that says "soldier unit" counts a specialist figure as a figure is not stated. | Proposed ruling in section 5: cards that restore or count figures ignore the specialist. |
| G8 | Map layouts are images. | Not a missing source: each is transcribed hex by hex. Unit counts are left for that step. |

## 2. What the game has today

Inspected at `13afad8`.

| Area | Real path and type | State for the French |
|---|---|---|
| Sides | `Sources/GameCore/Model.swift`: `Side { british, german }`, used as "bottom seat" and "top seat" (`baselineAtTop`, `retreatRowStep`), as the key of hands, HQ and medals, and in saved games | The French always sit at the bottom, opposite the Germans. The seat stays; a **nation** is added for presentation. `ScenarioRules.sideNames` already renames the British seat ("Canadian" at Vimy). |
| Units | `UnitKind { infantry, machineGun, mortar }`, `UnitTypeDef` | French infantry, machine-gun and mortar teams have exactly the base values (p. 8). **No new unit rules.** |
| Bomber | `BattleUnit.bomber: Bool`; `UnitPlacement.bomber`; `preview` adds +1 close die and Deadly at range 2; set-up via `pendingBombers` / `.placeBomber` and `BomberPlacement` | Becomes one case of a general specialist. |
| Reserve artillery | `Artillery.swift`, `ScenarioRules.artillery`, `ObservationRule`, `freeTargetingDice` | Same rules (p. 14). The French token only changes the label. The Forward Observer needs observation to depend on the target. |
| Terrain | `Terrain.swift`: has `bunker` as a **custom, non-book** terrain; `building`, `ruins`, `hills`, `trench`; overlays `wire`, `craters` | Bunker gets its official values; church and waterway are new; fortified position comes from shared prep S3. |
| Medals | `MedalObjective` (temporary, permanent, majority; immediate or start of turn; `requires` chain; `initialHolder`), `breakthroughSide`, `timePressureSide` | Covers most French scenarios. Extensions listed in section 7. |
| First player | `firstSide`, `rollForFirstPlayer` (two targeting dice) | Scenario 50 needs a different roll-off (four battle dice, most HQ symbols, ties to the Germans). |
| No-Man's-Land shelling | `shellNoMansLand(rows:by:)`, craters on open hexes only | Scenario 50 lets the shelling player choose rows; scenario 52 also turns unoccupied trench and bunker hexes into craters. |
| Cards, turn sequence, AI, saves | As described in the Tanks plan, section 2 | No deck changes. AI needs specialist placement and specialist-aware scoring. Saves need shared prep S2. |
| Artwork | `Rendering/SoldierArt.swift` (`uniform(_ side:)`, `rifleman`, `crewman`, `head`), `Emblems.swift` (Union Jack, Iron Cross), `Palette.swift`, `Audio/SoundFX.swift` (`victoryBritish`, `victoryGerman`) | About 14 places in the app test `side == .british` for presentation. They move to a nation lookup. |
| Scenario picker | `Scenarios/ScenarioLibrary.swift`, `ScenarioSelectView.swift` | Needs the "Requires Tanks Expansion" label (shared prep S1). |

## 3. French inventory

| Item | Source | Reuse or new |
|---|---|---|
| 48 infantry figures (12 units), 3 machine-gun teams, 3 mortar teams | p. 2, p. 8 | **Reuse** `UnitKind` and all rules. New presentation only. **Owner's requirement: French figures wear blue uniforms** in `SoldierArt.uniform`, **and war-time accurate headgear by year** through `SoldierArt.headgear(for:year:)` (already on `main` for the British and Germans): in 1914 a dark blue coat, red trousers and the red kepi under its blue-grey cover; from 1915 horizon blue with the Adrian helmet, and blue is the French colour for the turn banner, the active-player pill, the map frame and objective chips in `Palette.side`. |
| 3 French Bombers | p. 2, p. 9 | Reuse the Bomber rules. |
| 14 French special personnel figures (plus 18 British and 18 German) | p. 2, p. 9 | **New rules**: section 4. |
| Reserve artillery tokens 2/3 and 4/5 | p. 2, p. 14 | Reuse. Strengths 2–5 already fit `SideAssets.artillery`. |
| 10 French/German Victory Medal tokens | p. 2, p. 4 | Reuse. New tricolour medal and flag drawn in `Emblems.swift`. |
| 33 terrain tiles: bunker/fort, church, waterway, plus base types | pp. 15–16 | Bunker: re-value the existing custom terrain. Church and waterway: new. |
| 5 fortified position / wire markers | p. 17 | Shared prep S3. |
| Victory music, turn banner colour, side name | — | New, original: a French fanfare in `SoundFX`, blue in `Palette.side`. |

Proposed model change: `enum Nation: String, Codable { british, german, french }` and `ScenarioRules.nations: [Side: Nation]` (default: bottom British, top German). `Side` keeps its two cases and its raw values, so saves, cards and the engine are untouched. Rendering and audio ask `state.nation(of: side)`.

## 4. Special personnel

Common rules (French p. 9; first printed as a Rule Update in Tanks p. 17):

- One specialist per unit, added at set-up as an **extra figure**, attached to its host for the whole battle and not transferable.
- It never counts as a figure for losses.
- **Casualty check:** whenever the host loses one or more figures in a combat, the opponent rolls 1 die; on a Deadly the specialist is also removed. Its ability is lost from that moment. No medal for a specialist.
- When the host's last figure falls, the specialist is removed with it.

Figures available per army (p. 9): German 3 Bomber, 3 Elite, 1 Engineer, 2 Flame-thrower, 2 Heavy Weapons, 3 Light Machine Gun, 2 Marksman, 3 Officer, 2 Spotter. British 3, 3, 1, **0**, 2, 3, 4, 3, 2. French 3, 2, 1, 1, 1, 2, 2, 3, 2.

| Type | Nations | Host unit | Ability | Timing | Card interactions | Page |
|---|---|---|---|---|---|---|
| Bomber | all | infantry | +1 die in close combat; Deadly also hits at range 2 | in `preview` | Stacks with Hand Grenade and Trench Raid dice | 9 |
| Elite | all | infantry | May move up to 2 hexes **and** battle | movement and battle eligibility | Infantry Assault already allows 2-and-battle, so no gain there; Trench Raid's 4 hexes still wins | 10 |
| Engineer | all | infantry, or a tank | (a) Enters a wire hex, removes the wire and may still battle. (b) If not adjacent to an enemy: instead of moving and battling, fortify its own or an adjacent hex for 2 HQ. (c) Instead of moving and battling, repair an adjacent damaged bridge. (d) On a tank: +1 recovery die | (a) on entering the hex; (b), (c) as the unit's action for the turn; (d) on the recovery roll | (a) makes Wire Cutters redundant for that unit. (c) and (d) need Tanks (G5) | 10 |
| Flame-thrower | German, French (British have none) | infantry | Its close-combat target may not ignore Flags, even in a bunker. If the unit moved more than 1 hex it may not battle | close combat | Same effect as Lice for that attack; Hold at All Costs, played later in the turn order, still wins by the "later card" rule | 10, 15 |
| Heavy Weapon Loader | all | machine gun or mortar | Machine gun: 4 dice at range 2–3. Mortar: 3 dice at range 2–3 | dice table | Adds to Machine Gun Barrage and Mortar Barrage | 10 |
| Light Machine Gun | all | infantry | Dice become 4 close · 3 · 1 · 1; moves as infantry; may cross fire with machine-gun units | dice table; Cross Fire | Not a machine-gun unit for Machine Gun Barrage or Reposition (it stays infantry). Proposed ruling | 11 |
| Marksman | all | infantry | If the unit did not move: +1 die in ranged combat (3 · 2 · 2 at range 2–4) | ranged combat | Stacks with Storm of Fire | 11 |
| Officer | all | infantry | Moves 1 and battles, or 3 without battling. After a successful close combat it may gain ground and close-combat a second time | movement; after close combat | Its second combat is the same thing Battle Fury gives. Proposed ruling: an Officer unit does not also need or benefit from Battle Fury that turn | 11 |
| Spotter | all | mortar | A ranged hit places a range marker on the target unit. Any mortar firing at a marked unit rolls +1 die and its Deadly results hit. The marker goes when the target moves, retreats or is eliminated (and is not placed if the hit made it retreat) | after a hit; on later mortar fire | Adds to Mortar Barrage | 11 |
| Forward Observer | all | infantry (the same Spotter figure) | When the unit has line of sight to an enemy within 5 hexes, the reserve artillery's first targeting die against that enemy is free. The maximum number of dice is unchanged | when ordering the reserve artillery | Works with Artillery Bombard and Box Barrage; Shell Shortage still removes 2 dice | 11 |

Deployment:

- **Assigned by the scenario:** labelled on the map and placed at set-up (p. 9).
- **Additional:** each scenario lists "Personnel N" per side (p. 12). The player chooses the types. Rules: any friendly unit already deployed, the proper host type, one per unit, and the player who moves first places all of theirs first.
- **Earlier scenarios (optional):** a table recommends extra figures for base scenarios 3–18 (p. 12) and tank scenarios 21–40 (p. 13), in addition to Bombers already there. By agreement, players may also swap a pre-assigned figure for another type.
- **Optional historical guideline:** a table of first year and maximum number per army (p. 13), for example no British flame-throwers, Officers at most one per section. Kept as a separate optional setting, off by default.

### How the engine models it

- `enum Specialist: String, Codable { bomber, elite, engineer, flamethrower, heavyWeapons, lightMachineGun, marksman, officer, spotter }` and `BattleUnit.specialist: Specialist?` in `Sources/GameCore/Model.swift`. The old `bomber: Bool` is read from existing saves and scenario files and mapped to `.bomber`; `UnitPlacement.bomber` keeps working and `UnitPlacement.specialist` is added.
- **Ordinary figures and the specialist are tracked separately.** `strength` and `fullStrength` keep counting ordinary figures only, so medals, Replacements, Physician and Stretcher Bearer (which all count figures) are unchanged. The specialist is the one optional extra.
- **Loss:** `inflict` (in `GameEngine.swift`) removes figures as now. If the unit survives and has a specialist, the engine rolls one die from `state.rng` and emits `specialistChecked(id:, face:)`; on a Deadly it clears `specialist` and emits `specialistLost`. If the unit is destroyed the specialist goes with it. The rule says "loses one or more figures in combat"; the plan applies the same check to a figure lost because a retreat was blocked, and that reading is to be confirmed.
- **Available actions follow automatically.** Every ability is a query that reads `unit.specialist` at the moment of use (`moveAndFireLimit`, `legalMoves`, the dice table in `preview`, `canClearWire`, `freeTargetingDice`). Nothing is cached, so the moment the figure is lost the unit's moves, dice and buttons revert to the plain unit's. The UI reads the same queries.
- **Range marker:** `BattleUnit.rangeMarked: Bool`, cleared in `relocate`, `applyRetreats` and on removal.
- **Set-up:** `pendingBombers` becomes `pendingPersonnel: [PersonnelPlacement(side, count, allowed)]` and `.placeBomber(unitID)` becomes `.placeSpecialist(unitID:, type:)`. The existing `.setup` phase, its UI prompt and `SimpleAI.placeBomber` are generalised. Old commands still decode so saved histories replay.
- **Scenario data:** `ScenarioDefinition.personnel: [Side: Int]`, and a built-in table for scenarios 3–18 and 21–40 that is applied only when the "additional special personnel" option is on. With the option off, earlier scenarios play exactly as today.
- **AI:** places Officers and Elites on infantry nearest the enemy, Marksmen and Light Machine Guns on infantry in cover with a field of fire, Loaders and Spotters on the support teams, the Forward Observer where it sees most enemies. In play it values an Officer's second close combat, an Elite's two-hex assault and a marked target for its mortars, and it prefers to hit units carrying a specialist.

## 5. Card notes

No deck changes. Only where a specialist changes a card's effect:

| Card | Effect with specialists |
|---|---|
| Replacements, Physician | Restore ordinary figures only, up to `fullStrength`. A lost specialist never returns. (Proposed ruling, G7.) |
| Stretcher Bearer | "Exactly one figure remaining" counts ordinary figures. The specialist leaves with the unit. |
| Body Armour | If it cancels all figure losses, no casualty check is made. |
| Three on a Match, reserve artillery | A hit that removes a figure triggers the casualty check like any combat. |
| Wire Cutters | Not needed by a unit with an Engineer. |
| Machine Gun Barrage, Reposition | Do not apply to infantry with a Light Machine Gun. |
| Battle Fury | See Officer. |
| Infantry Assault, Rush & Rotation, Trench Raid | The card's movement replaces the Officer's and Elite's; the more generous value applies. |

Card targeting itself (soldier unit, battlefield unit, reserve artillery) is owned by the Tanks branch and is not changed here.

## 6. First playable milestone, and the combined milestone

**First: Scenario 42, Verdun (Beaumont) – 22 February 1916, p. 20.** It needs only the base game plus this expansion.

Why this one:

- It is a French-against-German battle on terrain the engine already has: trenches, buildings, wire, craters and hills. It has **no bunker, no church, no waterway and no tank**, so the faction can be proven before any new terrain.
- It exercises the special-personnel system from both directions: the Germans arrive with figures assigned on the map (Bomber, Flame-thrower, Elite, Light Machine Gun, two Officers), the French with an Officer, and the French player also deploys one **additional** figure of their choice (Personnel: German 0, French 1).
- Its two fortified positions are the small shared terrain token (S3).
- Every victory rule already exists in `MedalObjective`: a German start-turn temporary medal for any French trench hex, a five-building majority objective that the French hold at the start, and time pressure on the Germans. Assets: German 5 Command / 3 Combat / 10 HQ / artillery 4, French 5 / 3 / 4 / 3. Germans move first and roll the shelling. 6 medals.

So the first milestone is: French presentation, `Specialist` with the five types this map uses, the casualty check, the set-up choice of one figure, fortified positions, save and load, and the AI playing either side. The remaining types (Engineer, Marksman, Heavy Weapons, Spotter and Forward Observer) follow in F2.

**Combined-expansion milestone: Scenario 54, Nivelle Offensive (La Folie Farm) – 4 April 1917, p. 32.** It is the smallest French battle that cannot be played without Tanks: the Germans have two **field artillery** units, a unit type that exists only in the Tanks expansion (Tanks p. 16). Its rules are fully sourced, so it can be finished as soon as both branches are merged. It also has a special medal rule: when the last crew figure falls the French gain a medal but the gun stays; occupying a gun's hex gives 2 permanent medals and removes it; each farm building is a start-turn permanent medal. Assets 5/3/5/3 each side, French move first, no shelling, 5 medals.

The first French battle with **tanks** is Scenario 55, Nivelle Offensive (Caronne) – 16 April 1917, p. 33 (three Schneiders). It is the test of "French tank scenarios use the same tank rules", but it is blocked on G1 until the French tank specifications are supplied.

## 7. Scenario catalogue

18 scenarios, numbered 41–58, pp. 19–36. Assets are Command / Combat / HQ / reserve artillery / additional Personnel. All have special personnel assigned on the map as well (G4). Germans are at the top in every scenario.

| # | Title (as printed) | Page | Medals | German | French | First | Terrain beyond the base set | Victory conditions and special rules | Requires |
|---|---|---|---|---|---|---|---|---|---|
| 41 | Verdun (Bois des Caures) – 21–22 February 1916 | 19 | 6 | 5/3/12/4/0 | 5/5/6/3/1 | German | Bunkers ×3 | Each bunker a start-turn permanent medal for the Germans; German breakthrough; time pressure on the Germans; German shelling | French Army |
| 42 | Verdun (Beaumont) – 22 February 1916 | 20 | 6 | 5/3/10/4/0 | 5/3/4/3/1 | German | Fortified positions ×2 | Any French trench hex (German, start-turn temporary); 5 buildings majority, French start with 1; time pressure; German shelling | French Army |
| 43 | Verdun (Samogneux) – 24 February 1916 | 21 | 7 | 5/3/10/4/0 | 5/3/4/3/0 | German | Fortified positions | 5 buildings majority (French start with 1); the 10 hexes of Hill 344, majority, worth **2 to the Germans or 1 to the French** (French start with 1); time pressure; German shelling | French Army |
| 44 | Verdun (Fort Douaumont) – 25 February 1916 | 22 | 6 | 5/4/8/2/1 | 4/3/4/2/1 | German | Bunkers (the fort) | Each fort bunker a start-turn permanent medal for the Germans; 5 buildings majority for the Germans; time pressure; German shelling; fort artillery is a "heavy mortar unit" (G2) | French Army |
| 45 | Verdun (Across the Meuse) – 6–9 March 1916 | 23 | 7 | 5/3/5/3/0 | 5/3/5/3/0 | German | Stream (fordable) | 1 medal while no French unit is in the 5 hexes of Bois des Corbeaux, +1 if also none in the 3 hexes of Bois des Cumières; any French trench hex; time pressure; German shelling; a unit on a stream hex may still battle | French Army |
| 46 | Verdun (Le Mort Homme) – 13–20 March 1916 | 24 | 6 | 5/3/5/4/0 | 5/3/5/4/0 | German | Stream (fordable); fortified positions | 1 medal while no French unit is on the 8 hexes of Mort-Homme, 1 for the 7 hexes of Hill 304; any French trench hex; time pressure; German shelling; may battle on the stream | French Army |
| 47 | Verdun (Fort Vaux) – 7–8 March 1916 | 25 | 7 | 5/3/10/4/0 | 5/3/6/4/0 | German | Bunkers (the fort) | Each bunker a start-turn permanent medal for the Germans; 5 buildings of Vaux village majority for the Germans; time pressure; German shelling | French Army |
| 48 | Verdun (Malancourt) – 20–22 March 1916 | 26 | 6 | 5/4/7/3/1 | 5/2/10/4/1 | German | Stream (fordable) | 4 buildings of Malancourt and Haucourt majority for the Germans; a start-turn **permanent** medal for occupying any Hill 304 hex; time pressure; no shelling; may battle on the stream | French Army |
| 49 | Verdun (French Attack on Fort Douaumont) – 22 May 1916 | 27 | 6 | 5/4/10/4/0 | 5/4/10/4/0 | French | Bunkers (the fort) | Each bunker a start-turn permanent medal for the **French**; time pressure on the French; French shelling | French Army |
| 50 | Verdun (Fight for Fort Vaux) – 2–6 June 1916 | 28 | 7 | 5/3/8/3/4 | 5/3/8/3/3 | Roll: 4 battle dice each, most HQ symbols, ties to the Germans | Bunkers ×3 | 3 bunkers majority, French start with 1; the first player shells and may **choose which rows**, nearest first, no going back | French Army |
| 51 | Verdun (Fleury) – 23 June 1916 | 29 | 7 | 5/3/5/3/3 | 5/3/10/4/4 | German | Bunkers (Fort Souville) | 4 buildings of Fleury majority, French start with 1; each Fort Souville bunker a start-turn permanent medal for the Germans; time pressure; German shelling | French Army |
| 52 | Verdun (French Retake Fort Douaumont) – 24 October 1916 | 30 | 8 | 4/2/5/2/3 | 5/4/12/5/4 | French | Bunkers (the fort) | Each bunker a start-turn permanent medal for the French; any German second-line trench hex; French shelling, which **also turns unoccupied trench and bunker hexes it hits into craters** | French Army |
| 53 | Nivelle Offensive (St. Quentin) – 1–4 April 1917 | 31 | 6 | 5/3/8/3/2 | 5/5/10/4/3 | French | Somme Canal (fordable) | A permanent medal for each village hex (building or rubble) occupied at the start of the French turn; a temporary medal for each hill hex occupied; time pressure on the French; no shelling | French Army |
| 54 | Nivelle Offensive (La Folie Farm) – 4 April 1917 | 32 | 5 | 5/3/5/3/3 | 5/3/5/3/4 | French | — | German **field artillery ×2**: medal for the last crew figure but the gun stays; 2 permanent medals for occupying a gun's hex; a permanent medal per farm building at the start of the turn; time pressure on the French; no shelling | French Army **+ Tanks** (field artillery) |
| 55 | Nivelle Offensive (Caronne) – 16 April 1917 | 33 | 6 | 5/3/8/4/3 | 5/4/8/3/3 | French | — | **Schneider tanks ×3** (or two with one Saint-Chamond and one extra French figure); a temporary medal for each French unit on a German trench hex; time pressure; French shelling | French Army **+ Tanks**; blocked on G1 |
| 56 | Nivelle Offensive (Caronne afternoon) – 16 April 1917 | 34 | 6 | 5/3/8/4/3 | 5/3/8/3/3 | German | — | **Schneider tanks ×2** (or one Saint-Chamond); a medal for each French unit on the German second line; time pressure; no shelling, or optionally reuse the craters from scenario 55 | French Army **+ Tanks**; blocked on G1 |
| 57 | Nivelle Offensive (Berry-au-Bac) – 16 April 1917 | 35 | 7 | 4/2/4/4/0 | 4/2/8/4/3 | French | — | **Schneider tanks ×3**; a medal for each French unit on the German third line; 1 medal for the majority in the second line; time pressure; French shelling | French Army **+ Tanks**; blocked on G1 |
| 58 | Nivelle Offensive (Moulin-de-Laffaux) – 5 May 1917 | 36 | 8 | 4/2/4/4/0 | 4/2/8/4/4 | French | Windmill (a building hex) | **Schneider tanks ×3**; chained medals for the first, second and third German trench lines; a permanent medal for the windmill; time pressure; French shelling | French Army **+ Tanks**; blocked on G1 |

So 13 scenarios (41–53) run on this branch alone, and 5 (54–58) carry `requires: ["frenchArmy", "tanks"]`. With Tanks unavailable the picker lists those five with "Requires Tanks Expansion" beside the title and the **To Battle** button disabled. Once both are present they use the Tanks branch's `TankRules`, `tankMoveValue` and confirmation code unchanged; the French branch adds no tank logic of its own, only two entries in `TankModel` when G1 is resolved.

Verification done for this plan: the 18 numbers, titles and dates were checked against the scenario list on p. 18 and each scenario heading; assets, first player and victory text against each scenario page. Scenarios 42, 43, 46, 53, 54 and 55 were also checked against their map images.

Objective and set-up extensions these scenarios need beyond today's `MedalObjective`:

| Need | Scenarios | Change |
|---|---|---|
| A different medal value for each side | 43 | Shared prep S4 |
| "Held while **no enemy** unit is in the group", with a second group as a bonus | 45, 46 | Shared prep S4 |
| A medal **per occupying unit** on a trench line | 55, 56, 57 | New objective kind |
| A permanent medal per hex, each scored once | 53, 54, 58 | Already expressible as one permanent objective per hex |
| Gun stays after its crew falls; capture by occupation | 54 | Scenario flag on the field artillery (after Tanks) |
| First player by HQ-symbol roll-off | 50 | New `firstPlayerRule` |
| Chosen shelling rows | 50 | New set-up choice |
| Shelling destroys empty trench and bunker hexes | 52 | Flag on `shellNoMansLand` |
| A unit on a stream may still battle | 45, 46, 48 | Scenario flag on the waterway |

## 8. Proposed changes by file

| Path | Change |
|---|---|
| `Sources/GameCore/Model.swift` | `Specialist`, `BattleUnit.specialist`, `rangeMarked`; legacy `bomber` decoding; `.placeSpecialist`, engineer commands (`.fortify`, `.repairBridge`); events `specialistChecked`, `specialistLost`, `rangeMarked` |
| `Sources/GameCore/ScenarioRules.swift` | `Nation`, `nations`, `PersonnelPlacement`, new objective kinds, `firstPlayerRule` |
| `Sources/GameCore/Scenario.swift` | `UnitPlacement.specialist`, `personnel`, legend codes for bunker, church and waterway, built-in optional personnel table for scenarios 3–18 and 21–40 |
| `Sources/GameCore/Terrain.swift` | Official bunker values (ranged: 2 Soldiers and all Flags; close: 1 Soldier and all Flags, except against a flame-thrower); church (as a building but 2 Flags); "battle on stream" flag |
| `Sources/GameCore/GameEngine.swift` | `preview` (specialist dice, Marksman, Flame-thrower, range marker), `moveAndFireLimit` and `legalMoves` (Elite, Officer, Engineer on wire), set-up phase generalised, casualty check in `inflict`, Officer's second close combat |
| `Sources/GameCore/Artillery.swift` | Forward Observer: free first die per target; scenario 50 and 52 shelling variants |
| `Sources/GameCore/Attacks.swift` | Machine Gun Cross Fire (G6), needed by the Light Machine Gun |
| `Sources/GameCore/SimpleAI.swift` | `placeSpecialist`, specialist-aware scoring |
| `Sources/TheGreatWarApp/Rendering/SoldierArt.swift`, `Emblems.swift`, `Palette.swift`, `UnitNode.swift` | French uniform, tricolour, specialist figures on a square base (as the book describes), range marker |
| `Sources/TheGreatWarApp/Audio/SoundFX.swift` | Original French victory fanfare |
| `Sources/TheGreatWarApp/GameViewModel.swift`, `UserInterface/BattleView.swift` | Set-up chooser for the figure type; unit panel shows the specialist and what it grants; Fortify button |
| `Sources/TheGreatWarApp/Scenarios/ScenarioSelectView.swift` | Shows each side's assigned and additional personnel; the "Requires Tanks Expansion" label (S1) |
| `Sources/TheGreatWarApp/UserInterface/HowToPlayView.swift` | A "Special Personnel" chapter and the new terrain rows |
| `Tests/GameCoreTests/FrenchArmyTests.swift` (new) | Every row of sections 4 and 7 |
| `LocalContent/Scenarios/41…58_*.json` (not committed) | Transcribed layouts with `requires` |

## 9. Milestones

- [ ] **F0 Shared prep** (S1–S4, on `main`).
- [ ] **F1 Scenario 42 (Beaumont), playable from set-up to victory.** `Nation` and French presentation; `Specialist` with Bomber, Officer, Elite, Flame-thrower and Light Machine Gun dice; the casualty check; assigned figures from the map; the French player's one additional figure at set-up; fortified positions. **Includes save and load (during set-up and mid-battle) and the AI playing both sides, including its set-up choice.**
- [ ] **F2 The rest of the personnel system.** Engineer (wire, fortify), Marksman, Heavy Weapons, Spotter and range markers, Forward Observer; Machine Gun Cross Fire; the optional personnel table for scenarios 3–18; the optional historical-timing limits.
- [ ] **F3 Verdun.** Bunker, church, stream; the objective extensions; scenarios 41, 43–52 including the scenario 50 roll-off and row choice and the scenario 52 shelling.
- [ ] **F4 Nivelle without tanks.** Scenario 53 (Somme Canal).
- [ ] **F5 Gating.** Scenarios 54–58 registered with `requires` and shown as needing Tanks. This is the point at which the branch is complete on its own.
- [ ] **C1 Combined (after both merge).** Scenario 54 with the Tanks field artillery; the optional personnel table for scenarios 21–40; Engineer on tanks and bridge repair.
- [ ] **C2 Combined, blocked on G1.** `TankModel.schneider` and `.saintChamond`; scenarios 55–58.

## 10. Acceptance checks for F1

1. Scenario 42 appears in the picker as a French battle, with the tricolour, French side name and blue figures; the Germans are unchanged.
2. Set-up asks the French player to add 1 special personnel figure, offers only types the French have and only valid hosts, and refuses a unit that already has one.
3. Units with assigned figures show the extra figure on a square base and the unit panel names it and what it grants.
4. An Officer unit can move 3 hexes without battling; after a successful close combat it may advance and close-combat once more.
5. An Elite unit can move 2 hexes and still battle; a plain infantry unit cannot.
6. A Light Machine Gun unit rolls 4 dice in close combat and 3 at range 2.
7. A Flame-thrower unit's close-combat target in a trench cannot ignore Flags; if the unit moved 2 hexes it cannot battle.
8. When a unit with a specialist loses a figure, exactly one extra die is rolled; on a Deadly the specialist disappears, no medal is awarded, and the unit's move and dice revert at once (unit tests with fixed seeds).
9. A unit on a fortified position ignores 1 more Soldier and 1 more Flag than the hex alone gives.
10. The Germans gain a medal at the start of their turn while a unit holds a French trench hex; the French start with the buildings medal; the French may take a medal on a Recon card. `MedalTests` still accounts for every medal.
11. Save during set-up and again mid-battle, quit, Continue Battle: specialists, the pending set-up choice and the medal state are restored and the replay log matches.
12. Ten AI-vs-AI games of scenario 42 finish with a winner and only legal commands.
13. With `Expansions.installed == [.frenchArmy]`, scenarios 54–58 are listed with "Requires Tanks Expansion" and cannot be started; base scenarios 1–18 play as before with the personnel option off; all 121 existing tests pass.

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
