import Foundation

public struct AttackPreview: Sendable, Hashable {
    public let attackerID: Int
    public let targetID: Int
    public let target: HexCoord
    public let range: Int
    public let isClose: Bool
    public let baseDice: Int
    public let attackerPenalty: Int
    public let dice: Int
    public let ignoreSoldiers: Int
    public let ignoreFlags: Int
    public let targetStrength: Int
    public let expectedHits: Double
    public let retreatChance: Double
    public let eliminationChance: Double
    public var cardNotes: [String] = []
    /// Deadly sides score hits (close combat; Bomber at range 2).
    public var deadlyHits = false

    public var notes: [String] {
        var n: [String] = [isClose ? "Close combat: Soldier, Burst and Deadly hit." : "Ranged fire: Soldier and Burst hit."]
        n.append(contentsOf: cardNotes)
        if attackerPenalty > 0 { n.append("Attacker entered difficult terrain: −\(attackerPenalty) die.") }
        if ignoreSoldiers > 0 { n.append("Target terrain ignores \(ignoreSoldiers) Soldier symbol(s).") }
        if ignoreFlags > 0 { n.append("Target terrain ignores \(ignoreFlags) Flag(s).") }
        return n
    }
}

/// Exact combat odds by enumerating every die outcome (dice counts are small).
public enum Dice {
    public struct Outcome: Sendable { public var hits: Int; public var flags: Int; public var hq: Int }

    public static func score(_ faces: [DieFace], close: Bool, ignoreSoldiers: Int, ignoreFlags: Int) -> Outcome {
        let soldiers = faces.filter { $0 == .soldier }.count
        var hits = max(0, soldiers - ignoreSoldiers) + faces.filter { $0 == .burst }.count
        if close { hits += faces.filter { $0 == .deadly }.count }
        let flags = max(0, faces.filter { $0 == .flag }.count - ignoreFlags)
        return Outcome(hits: hits, flags: flags, hq: faces.filter { $0 == .hq }.count)
    }

    /// (expected hits, P(retreat flag but survives), P(eliminated by hits alone)).
    /// Exact, via the multinomial distribution over symbol counts (no per-roll enumeration).
    public static func odds(dice: Int, close: Bool, ignoreSoldiers: Int, ignoreFlags: Int,
                            strength: Int) -> (Double, Double, Double) {
        guard dice > 0 else { return (0, 0, 0) }
        let n = min(dice, 12)
        var fact = [1.0]
        for i in 1...n { fact.append(fact[i - 1] * Double(i)) }
        let pSoldier = 2.0 / 6.0, pOther = 1.0 / 6.0
        var eh = 0.0, flagged = 0.0, killed = 0.0
        for so in 0...n {
            for bu in 0...(n - so) {
                for hq in 0...(n - so - bu) {
                    for fl in 0...(n - so - bu - hq) {
                        let de = n - so - bu - hq - fl
                        let ways = fact[n] / (fact[so] * fact[bu] * fact[hq] * fact[fl] * fact[de])
                        let p = ways * pow(pSoldier, Double(so)) * pow(pOther, Double(n - so))
                        let hits = max(0, so - ignoreSoldiers) + bu + (close ? de : 0)
                        eh += p * Double(hits)
                        if hits >= strength { killed += p } else if fl > ignoreFlags { flagged += p }
                    }
                }
            }
        }
        return (eh, flagged, killed)
    }
}

/// The deterministic rules engine. The only way to change a GameState.
public enum GameEngine {

    // MARK: Setup

    public static func newGame(scenario: ScenarioDefinition, seed: UInt64,
                               cards: [CardDefinition] = CardLibrary.standard,
                               combatCards: [CombatCardDefinition] = CombatLibrary.standard) -> GameState {
        var rng = SeededRNG(seed: seed)
        var units: [BattleUnit] = []
        let map = scenario.makeMap()
        for (i, p) in scenario.units.enumerated() where map.contains(HexCoord(p.col, p.row)) {
            units.append(BattleUnit(id: i + 1, side: p.side, kind: p.kind,
                                    position: HexCoord(p.col, p.row),
                                    strength: p.strength ?? p.kind.def.maxStrength,
                                    bomber: (p.bomber ?? false) && p.kind == .infantry))
        }
        // One command deck shared by both players, as in the box.
        var deck = CardLibrary.makeDeck(from: cards)
        rng.shuffle(&deck)
        var hands: [Side: [CommandCard]] = [:]
        var sizes: [Side: Int] = [:]
        for side in [scenario.firstSide, scenario.firstSide.opponent] {
            let n = min(scenario.assets(side).commandCards, deck.count)
            sizes[side] = scenario.assets(side).commandCards
            hands[side] = Array(deck.prefix(n))
            deck.removeFirst(n)
        }
        var rules = MatchRules(handSize: scenario.handSize, medalsToWin: scenario.medalsToWin, firstSide: scenario.firstSide)
        rules.handSizes = sizes
        var state = GameState(
            scenarioName: scenario.name, map: map, units: units,
            rules: rules,
            activeSide: scenario.firstSide, turn: 1, phase: .playCard,
            hands: hands, decks: [:], discards: [:],
            activeCard: nil, ordered: [], orderSectors: [:], moved: [:], attacked: [],
            medals: [.british: 0, .german: 0],
            hq: [.british: scenario.assets(.british).hq, .german: scenario.assets(.german).hq], rng: rng,
            log: ["Battle begins: \(scenario.name)."], history: [], seed: seed, winner: nil)
        state.commandDeck = deck
        // One shared combat deck; each side starts with the scenario's number of cards.
        var combatDeck = CombatLibrary.makeDeck(from: combatCards)
        state.rng.shuffle(&combatDeck)
        state.combatDeck = combatDeck
        for side in Side.allCases {
            for _ in 0..<scenario.assets(side).combatCards { drawCombatCard(for: side, &state) }
        }
        // Scenario rules.
        var sr = ScenarioRules()
        sr.artillery = [.british: scenario.assets(.british).artillery, .german: scenario.assets(.german).artillery]
        sr.breakthroughSide = scenario.breakthroughSide
        sr.timePressureSide = scenario.timePressureSide
        sr.observation = scenario.observation
        if let n = scenario.britishName { sr.sideNames[.british] = n }
        sr.specialRules = scenario.specialRules ?? []
        state.scenarioRules = sr
        var setup: [GameEvent] = []
        state.objectives = scenario.allMedalObjectives
        for (i, o) in state.objectives.enumerated() {
            if let h = o.initialHolder {
                state.objectiveHolders[i] = h
                state.medals[h, default: 0] += o.value
            }
        }
        // Who moves first: fixed, or both roll two targeting dice (re-roll ties).
        if scenario.rollForFirstPlayer == true {
            var b = 0, g = 0
            repeat {
                b = state.rng.rollDie() + state.rng.rollDie()
                g = state.rng.rollDie() + state.rng.rollDie()
            } while b == g
            let first: Side = b > g ? .british : .german
            state.rules.firstSide = first
            state.activeSide = first
            setup.append(.firstPlayerRolled(british: b, german: g, first: first))
        }
        // No-Man's-Land shelling, rolled by the scenario's starting (or named) player.
        if let rows = scenario.noMansLandRows, !rows.isEmpty {
            shellNoMansLand(rows: rows, by: scenario.shellingSide ?? state.activeSide, &state, &setup)
        }
        // Scenario set-up choices (Bombers placed by each side, in order).
        state.pendingBombers = (scenario.bomberPlacement ?? []).filter { $0.count > 0 }
        if !state.pendingBombers.isEmpty { state.phase = .setup }
        startOfTurn(&state, &setup)
        updateObjectives(&state, &setup)
        state.log.append(contentsOf: setup.map(\.description))
        return state
    }

    // MARK: Queries (used by UI and AI; never mutate)

    public static func canAct(_ u: BattleUnit, in s: GameState) -> Bool {
        guard s.winner == nil, s.phase == .act, u.side == s.activeSide, s.activeCard != nil,
              s.pendingReconDraw.isEmpty else { return false }
        if s.ordered.contains(u.id) { return true }
        return orderSlot(for: u, in: s) != nil
    }

    /// The card section a new order for `u` would use, or nil if the card can't order it.
    public static func orderSlot(for u: BattleUnit, in s: GameState) -> Sector? {
        orderSlot(at: u.position, side: u.side, in: s)
    }

    /// The card section a new order at `hex` would use. Per-section cards (e.g. one unit in each
    /// section) track capacity per section; a hex shared by two sections uses whichever still has room.
    public static func orderSlot(at hex: HexCoord, side: Side, in s: GameState) -> Sector? {
        guard let card = s.activeCard else { return nil }
        let mine = card.sectors.filter { $0.contains(hex, mapWidth: s.map.width, for: side) }
        if card.perSector {
            return mine.first { sec in s.orderSectors.values.filter { $0 == sec }.count < card.count }
        }
        let used = s.orderSectors.values.filter { card.sectors.contains($0) }.count
        if used < card.count, let first = mine.first { return first }
        // Messenger Pigeons: with a single-section Recon/Probe/Attack card, 1 extra unit in each other section.
        if s.effects.contains(.messengerPigeons), card.sectors.count == 1, card.count < 99 {
            let others = Sector.allCases.filter { !card.sectors.contains($0) && $0.contains(hex, mapWidth: s.map.width, for: side) }
            return others.first { sec in !s.orderSectors.values.contains(sec) }
        }
        return nil
    }

    public static func eligibleUnits(in s: GameState) -> [BattleUnit] {
        s.units.filter { canAct($0, in: s) }
    }

    /// Reachable hexes and their movement cost.
    public static func legalMoves(for unitID: Int, in s: GameState) -> [HexCoord: Int] {
        guard let u = s.unit(unitID), canAct(u, in: s), !s.battleStarted,
              s.moved[u.id] == nil else { return [:] }
        // Machine Gun Barrage: the barraging machine guns stay put.
        if u.kind == .machineGun && s.effects.contains(.machineGunBarrage) { return [:] }
        var allowance = u.kind.def.moveAllowance
        // A unit leaving a mine crater must stop on the adjacent hex.
        if s.map.terrain(at: u.position) == .mineCrater { allowance = min(allowance, 1) }
        var best: [HexCoord: Int] = [:]
        var frontier: [(HexCoord, Int)] = [(u.position, 0)]
        while !frontier.isEmpty {
            let (p, cost) = frontier.removeFirst()
            if p != u.position && s.map.rules(at: p).stopsMovement { continue }
            for n in p.neighbors() where s.map.contains(n) && s.unit(at: n) == nil {
                let nc = cost + s.map.rules(at: n).moveCost
                guard nc <= allowance else { continue }
                if let b = best[n], b <= nc { continue }
                best[n] = nc
                frontier.append((n, nc))
            }
        }
        return best
    }

    /// Line of sight (rulebook p.14 and the hill rules on p.32). Units, blocking terrain and the
    /// board-edge half-hexes block. Hills block sight past them unless both firer and target are
    /// on hills; the target's own hex never blocks.
    public static func lineOfSight(from a: HexCoord, to b: HexCoord, in s: GameState) -> Bool {
        let path = a.line(to: b)
        guard path.count > 2 else { return true }
        let bothHigh = s.map.rules(at: a).elevated && s.map.rules(at: b).elevated
        for h in path.dropFirst().dropLast() {
            if !s.map.contains(h) || s.unit(at: h) != nil { return false }
            let r = s.map.rules(at: h)
            if r.blocksLOS { return false }
            if r.elevated && !bothHigh { return false }
        }
        return true
    }

    public static func preview(attacker: BattleUnit, target: BattleUnit, in s: GameState,
                               modifiers m: AttackModifiers = AttackModifiers()) -> AttackPreview? {
        let def = attacker.kind.def
        let range = attacker.position.distance(to: target.position)
        guard target.side != attacker.side, range >= 1, range <= def.range,
              range == 1 || !def.needsLOS || lineOfSight(from: attacker.position, to: target.position, in: s) else { return nil }
        let close = range == 1
        let base = def.diceByRange[range - 1]
        let here = s.map.rules(at: attacker.position)
        var penalty = (s.moved[attacker.id] ?? 0) > 0 ? here.attackerPenalty : 0
        // A unit battling from a hex with wire rolls 1 die fewer.
        if s.map.hasWire(attacker.position) { penalty += 1 }
        guard base - penalty > 0 else { return nil }
        // Combat card and special personnel bonuses.
        var notes = m.notes
        var bonus = m.extraDice + (close ? m.extraCloseDice : 0)
        let ownTurn = attacker.side == s.activeSide
        if ownTurn && s.effects.contains(.machineGunBarrage) && attacker.kind == .machineGun { bonus += 1; notes.append("Machine Gun Barrage: +1 die.") }
        if ownTurn && s.effects.contains(.mortarBarrage) && attacker.kind == .mortar { bonus += 1; notes.append("Mortar Barrage: +1 die.") }
        var deadly = close
        if attacker.bomber {
            if close { bonus += 1; notes.append("Bomber: +1 die in close combat.") }
            if range == 2 { deadly = true; notes.append("Bomber: Deadly sides also hit at range 2.") }
        }
        if s.map.hasWire(attacker.position) { notes.append("Battling from wire: −1 die.") }
        let dice = base - penalty + bonus
        let t = s.map.rules(at: target.position)
        var ignoreS = close ? t.ignoreSoldiersClose : t.ignoreSoldiersRanged
        var ignoreF = close ? t.ignoreFlagsClose : t.ignoreFlagsRanged
        // Hill: close combat from an adjacent hill gets no hill protection for the defender.
        if close && t.elevated && here.elevated && !s.map.hasCrater(target.position) { ignoreS = 0 }
        if m.flagsCannotBeIgnored { ignoreF = 0 }
        if ownTurn && !close && s.effects.contains(.gasAttack) && ignoreF > 0 { ignoreF = 0; notes.append("Gas Attack: target cannot ignore flags.") }
        let (eh, rc, ec) = Dice.odds(dice: dice, close: deadly, ignoreSoldiers: ignoreS, ignoreFlags: ignoreF, strength: target.strength)
        var p = AttackPreview(attackerID: attacker.id, targetID: target.id, target: target.position, range: range,
                              isClose: close, baseDice: base, attackerPenalty: penalty, dice: dice,
                              ignoreSoldiers: ignoreS, ignoreFlags: ignoreF, targetStrength: target.strength,
                              expectedHits: eh, retreatChance: rc, eliminationChance: ec, cardNotes: notes)
        p.deadlyHits = deadly
        return p
    }

    public static func adjacentEnemies(of u: BattleUnit, in s: GameState) -> [BattleUnit] {
        s.units.filter { $0.side != u.side && $0.position.distance(to: u.position) == 1 }
    }

    /// True if a barrage card lets this unit make its second attack now.
    static func barrageSecondAttack(_ u: BattleUnit, in s: GameState) -> Bool {
        guard s.attackCount[u.id] == 1 else { return false }
        return (u.kind == .machineGun && s.effects.contains(.machineGunBarrage))
            || (u.kind == .mortar && s.effects.contains(.mortarBarrage))
    }

    /// Whether the unit may still battle this turn (its own attack, a barrage's second, or Battle Fury).
    public static func mayBattle(_ u: BattleUnit, in s: GameState) -> Bool {
        guard s.pendingAdvance == nil, s.pendingReaction == nil, canAct(u, in: s) else { return false }
        let fury = s.battleFury.contains(u.id)
        let again = barrageSecondAttack(u, in: s)
        return fury || again || (!s.attacked.contains(u.id) && (s.moved[u.id] ?? 0) <= u.kind.def.moveAndFire)
    }

    public static func attackOptions(for unitID: Int, in s: GameState,
                                     modifiers: AttackModifiers = AttackModifiers()) -> [AttackPreview] {
        guard let u = s.unit(unitID), mayBattle(u, in: s) else { return [] }
        let fury = s.battleFury.contains(u.id)
        let again = barrageSecondAttack(u, in: s)
        let adjacent = adjacentEnemies(of: u, in: s)
        // Battle Fury is a close combat only.
        let candidates = (adjacent.isEmpty && !fury) ? s.units.filter { $0.side != u.side } : adjacent
        var options = candidates.compactMap { preview(attacker: u, target: $0, in: s, modifiers: modifiers) }
        // Mortar Barrage's second attack must be ranged.
        if again && u.kind == .mortar { options = options.filter { !$0.isClose } }
        return options
    }

    /// Empty wire hexes a mortar may shell (a Burst removes the wire).
    public static func wireTargets(for unitID: Int, in s: GameState) -> [HexCoord] {
        guard let u = s.unit(unitID), u.kind == .mortar, mayBattle(u, in: s),
              adjacentEnemies(of: u, in: s).isEmpty, !s.battleFury.contains(u.id) else { return [] }
        return s.map.wire.filter { h in
            s.unit(at: h) == nil && (2...u.kind.def.range).contains(u.position.distance(to: h))
        }.sorted { ($0.row, $0.col) < ($1.row, $1.col) }
    }

    /// An infantry unit on a wire hex may remove the wire instead of battling.
    public static func canClearWire(_ unitID: Int, in s: GameState) -> Bool {
        guard let u = s.unit(unitID), u.kind == .infantry, s.map.hasWire(u.position) else { return false }
        return mayBattle(u, in: s) && !s.battleFury.contains(u.id)
    }

    /// A unit of the breakthrough side on the enemy baseline that can still move may exit for a medal.
    public static func canExit(_ unitID: Int, in s: GameState) -> Bool {
        guard let u = s.unit(unitID), s.scenarioRules.breakthroughSide == u.side, canAct(u, in: s),
              !s.battleStarted, u.kind.def.moveAllowance > (s.moved[u.id] ?? 0) else { return false }
        let enemyBaseline = u.side.baselineAtTop ? s.map.height - 1 : 0
        guard u.position.row == enemyBaseline else { return false }
        // A unit that entered terrain that ends movement this turn may go no further.
        if (s.moved[u.id] ?? 0) > 0 && s.map.rules(at: u.position).stopsMovement { return false }
        return true
    }

    // MARK: Reserve artillery queries

    /// Cards that order battlefield units only (Assault, Forward) cannot order the reserve artillery.
    static func cardOrdersArtillery(_ c: CommandCard) -> Bool {
        c.count < 99 && c.definitionID != "forward"
    }

    /// Whether the active side's reserve artillery may fire on `target` now.
    public static func canOrderArtillery(at target: HexCoord, in s: GameState) -> Bool {
        guard s.winner == nil, s.phase == .act, let card = s.activeCard, cardOrdersArtillery(card),
              !s.artilleryFired, s.attacked.isEmpty, s.pendingAdvance == nil, s.pendingReaction == nil,
              s.pendingReconDraw.isEmpty, s.map.contains(target) else { return false }
        guard maxTargetingDice(for: s.activeSide, in: s) > 0 else { return false }
        if s.ordered.contains(artilleryOrderID) { return false }
        return orderSlot(at: target, side: s.activeSide, in: s) != nil
    }

    /// Pseudo unit id that records the artillery's order against the card's capacity.
    public static let artilleryOrderID = -1

    /// The side holding the Observation Advantage, if any.
    public static func observationAdvantage(in s: GameState) -> Side? {
        guard let o = s.scenarioRules.observation else { return nil }
        var area = Set(o.hexes)
        if o.includeAdjacent { for h in o.hexes { for n in h.neighbors() where s.map.contains(n) { area.insert(n) } } }
        let b = s.units.filter { $0.side == .british && area.contains($0.position) }.count
        let g = s.units.filter { $0.side == .german && area.contains($0.position) }.count
        return b > g ? .british : (g > b ? .german : nil)
    }

    /// Free targeting dice (Observation Advantage gives the first die free).
    public static func freeTargetingDice(for side: Side, in s: GameState) -> Int {
        observationAdvantage(in: s) == side ? 1 : 0
    }

    /// Most targeting dice the side can roll now: limited by battery strength and HQ (plus any free die).
    public static func maxTargetingDice(for side: Side, in s: GameState) -> Int {
        let strength = s.scenarioRules.artilleryStrength(side)
        return min(strength, s.hqCount(side) + freeTargetingDice(for: side, in: s))
    }

    /// The template hexes around a target, numbered 1-6 clockwise from the hex up-right of the
    /// target as seen by the firing player (the template's arrow points at the enemy baseline).
    public static func templateHexes(around t: HexCoord, firedBy side: Side) -> [HexCoord] {
        let n = t.neighbors()   // E, NE, NW, W, SW, SE (screen directions, row 0 at top)
        let order = side.baselineAtTop ? [n[4], n[3], n[2], n[1], n[0], n[5]]   // German: arrow points down the screen
                                       : [n[1], n[0], n[5], n[4], n[3], n[2]]   // British: arrow points up the screen
        return order
    }

    // MARK: Commands

    @discardableResult
    public static func apply(_ command: Command, to s: inout GameState) throws -> [GameEvent] {
        guard s.winner == nil else { throw RuleError.gameOver }
        var events: [GameEvent] = []

        // Scenario set-up (placing Bombers) comes before anything else.
        if s.phase == .setup {
            guard case .placeBomber = command else { throw RuleError.setupPending }
        }
        // Recon: the player first chooses which drawn card to keep (or takes a Time Pressure medal).
        if !s.pendingReconDraw.isEmpty {
            switch command {
            case .keepCommandCard, .takeTimePressureMedal: break
            default: throw RuleError.choicePending
            }
        }

        // While a defender may react, only their answer is accepted.
        if s.pendingReaction != nil {
            switch command {
            case .react, .declineReaction: break
            default: throw RuleError.reactionPending
            }
        }

        // An unanswered Gaining Ground offer lapses when the player does anything else.
        if s.pendingAdvance != nil {
            switch command {
            case .advance, .advanceWithFury, .holdGround: break
            default: s.pendingAdvance = nil
            }
        }

        switch command {
        case .playCard(let cardID):
            guard s.phase == .playCard else { throw RuleError.cardAlreadyPlayed }
            var hand = s.hand(s.activeSide)
            guard let idx = hand.firstIndex(where: { $0.id == cardID }) else { throw RuleError.cardNotInHand }
            let card = hand.remove(at: idx)
            s.hands[s.activeSide] = hand
            s.activeCard = card
            s.phase = .act
            events.append(.cardPlayed(side: s.activeSide, card: card.name))

        case .move(let uid, let to):
            let u = try actingUnit(uid, in: s)
            guard !s.battleStarted else { throw RuleError.battleStarted }
            guard s.moved[uid] == nil else { throw RuleError.alreadyMoved }
            guard let cost = legalMoves(for: uid, in: s)[to] else { throw RuleError.illegalMove }
            order(uid, &s, &events)
            if let i = s.units.firstIndex(where: { $0.id == uid }) { s.units[i].position = to }
            s.moved[uid] = cost
            events.append(.unitMoved(id: uid, from: u.position, to: to))

        case .attack(let uid, let tid):
            try performAttack(uid, tid, card: nil, &s, &events)

        case .attackWithCard(let uid, let tid, let cardID):
            let card = try combatCardInHand(cardID, side: s.activeSide, in: s)
            guard card.timing == .beforeOwnCloseCombat || card.timing == .beforeOwnCombat else { throw RuleError.wrongTiming }
            guard !s.combatPlayedOnOwnTurn else { throw RuleError.combatCardAlreadyPlayed }
            guard s.hqCount(s.activeSide) >= card.hqCost else { throw RuleError.notEnoughHQ }
            if card.timing == .beforeOwnCloseCombat, let u = s.unit(uid), let t = s.unit(tid),
               u.position.distance(to: t.position) != 1 { throw RuleError.wrongTiming }
            // Validate the attack on a scratch copy first so a refused attack doesn't spend the card.
            var trial = s
            var scratch: [GameEvent] = []
            try performAttack(uid, tid, card: card, &trial, &scratch)
            spendCombatCard(card, side: s.activeSide, &s, &events)
            s.combatPlayedOnOwnTurn = true
            try performAttack(uid, tid, card: card, &s, &events)

        case .playCombatCard(let cardID, let targetID):
            try playWithCommand(cardID, targetID: targetID, &s, &events)

        case .react(let cardID):
            guard let r = s.pendingReaction, r.cardID == cardID else { throw RuleError.noReaction }
            let card = try combatCardInHand(cardID, side: r.side, in: s)
            guard s.hqCount(r.side) >= card.hqCost else { throw RuleError.notEnoughHQ }
            s.pendingReaction = nil
            spendCombatCard(card, side: r.side, &s, &events)
            s.combatPlayedOnEnemyTurn = true
            if let d = s.unit(r.defenderID), let a = s.unit(r.attackerID) {
                let m = r.kind == .battleBack
                    ? AttackModifiers(extraDice: 1, notes: ["Butt & Bayonet: battle back with +1 die."])
                    : AttackModifiers(extraDice: 2, notes: ["Return Fire: +2 dice."])
                if let p = preview(attacker: d, target: a, in: s, modifiers: m) {
                    resolveAttack(p, side: d.side, &s, &events)
                }
            }

        case .declineReaction:
            guard s.pendingReaction != nil else { throw RuleError.noReaction }
            s.pendingReaction = nil

        case .endTurnChoosing(let choice):
            guard s.phase == .act else { throw RuleError.mustPlayCard }
            try endTurnEconomy(choice, &s, &events)
            endTurn(&s, &events)

        case .advance(let uid):
            guard let pa = s.pendingAdvance, pa.unitID == uid, s.unit(at: pa.to) == nil,
                  let i = s.units.firstIndex(where: { $0.id == uid }) else { throw RuleError.noAdvance }
            let from = s.units[i].position
            s.units[i].position = pa.to
            s.pendingAdvance = nil
            events.append(.unitAdvanced(id: uid, from: from, to: pa.to, battleFury: false))

        case .advanceWithFury(let uid, let cardID):
            // Battle Fury combat card: gain ground and make one bonus close combat.
            guard let pa = s.pendingAdvance, pa.unitID == uid, pa.battleFury, s.unit(at: pa.to) == nil,
                  let i = s.units.firstIndex(where: { $0.id == uid }) else { throw RuleError.noAdvance }
            let card = try combatCardInHand(cardID, side: s.activeSide, in: s)
            guard card.effect == .battleFury else { throw RuleError.wrongTiming }
            guard !s.combatPlayedOnOwnTurn else { throw RuleError.combatCardAlreadyPlayed }
            guard s.hqCount(s.activeSide) >= card.hqCost else { throw RuleError.notEnoughHQ }
            spendCombatCard(card, side: s.activeSide, &s, &events)
            s.combatPlayedOnOwnTurn = true
            let from = s.units[i].position
            s.units[i].position = pa.to
            s.battleFury.insert(uid)
            s.pendingAdvance = nil
            events.append(.unitAdvanced(id: uid, from: from, to: pa.to, battleFury: true))

        case .artillery(let target, let dice):
            try fireReserveArtillery(at: target, dice: dice, &s, &events)

        case .clearWire(let uid):
            guard canClearWire(uid, in: s), let u = s.unit(uid) else { throw RuleError.noWire }
            order(uid, &s, &events)
            s.attacked.insert(uid)
            s.attackCount[uid, default: 0] += 1
            s.map.wire.remove(u.position)
            if s.map.terrain(at: u.position) == .wire { s.map.setTerrain(.open, at: u.position) }
            events.append(.wireRemoved(hex: u.position))

        case .shellWire(let uid, let hex):
            guard wireTargets(for: uid, in: s).contains(hex), let u = s.unit(uid) else { throw RuleError.noWire }
            order(uid, &s, &events)
            s.attacked.insert(uid)
            s.attackCount[uid, default: 0] += 1
            var bonus = 0
            if s.effects.contains(.mortarBarrage) && u.side == s.activeSide { bonus = 1 }
            let n = u.kind.def.diceByRange[u.position.distance(to: hex) - 1] + bonus - (s.map.hasWire(u.position) ? 1 : 0)
            var rolls: [Int] = []
            for _ in 0..<max(0, n) { rolls.append(s.rng.rollDie()) }
            events.append(.shellsLanded(hex: hex, faces: rolls, onTarget: false))
            // No HQ for symbols rolled against wire; a Burst removes it.
            if rolls.contains(where: { DieFace(roll: $0) == .burst }) {
                s.map.wire.remove(hex)
                events.append(.wireRemoved(hex: hex))
            }

        case .exitBattlefield(let uid):
            guard canExit(uid, in: s), let u = s.unit(uid) else { throw RuleError.notOnBaseline }
            order(uid, &s, &events)
            s.units.removeAll { $0.id == uid }
            s.exitedUnits.append(uid)
            s.moved[uid] = (s.moved[uid] ?? 0) + 1
            s.medals[u.side, default: 0] += 1
            events.append(.unitExited(id: uid, side: u.side))
            events.append(.medalAwarded(side: u.side, reason: "breakthrough off the enemy baseline"))
            checkWin(&s, &events)

        case .keepCommandCard(let id):
            guard let keep = s.pendingReconDraw.first(where: { $0.id == id }) else { throw RuleError.cardNotInHand }
            s.hands[s.activeSide, default: []].append(keep)
            s.commandDiscard.append(contentsOf: s.pendingReconDraw.filter { $0.id != id })
            s.pendingReconDraw = []
            passTurn(&s, &events)

        case .takeTimePressureMedal:
            let side = s.activeSide
            guard !s.pendingReconDraw.isEmpty, s.scenarioRules.timePressureSide == side,
                  s.medalCount(side) + 1 < s.rules.medalsToWin else { throw RuleError.wrongTiming }
            // A medal instead of the second card: keep the first card drawn, return the other to the deck.
            s.hands[side, default: []].append(s.pendingReconDraw[0])
            s.commandDeck.insert(contentsOf: s.pendingReconDraw.dropFirst(), at: 0)
            s.pendingReconDraw = []
            s.medals[side, default: 0] += 1
            events.append(.medalAwarded(side: side, reason: "time pressure (Recon)"))
            passTurn(&s, &events)

        case .placeBomber(let uid):
            guard s.phase == .setup, let next = s.pendingBombers.first,
                  let i = s.units.firstIndex(where: { $0.id == uid }),
                  s.units[i].side == next.side, s.units[i].kind == .infantry, !s.units[i].bomber
            else { throw RuleError.invalidTarget }
            s.units[i].bomber = true
            events.append(.bomberPlaced(id: uid))
            s.pendingBombers[0].count -= 1
            if s.pendingBombers[0].count <= 0 { s.pendingBombers.removeFirst() }
            // Skip a side that has no infantry left to take a Bomber.
            while let n = s.pendingBombers.first,
                  !s.units.contains(where: { $0.side == n.side && $0.kind == .infantry && !$0.bomber }) {
                s.pendingBombers.removeFirst()
            }
            if s.pendingBombers.isEmpty {
                s.phase = .playCard
                startOfTurn(&s, &events)
            }

        case .holdGround:
            guard s.pendingAdvance != nil else { throw RuleError.noAdvance }
            s.pendingAdvance = nil

        case .endTurn:
            // Default end-of-turn choice: draw a combat card if there is room, otherwise take HQ.
            guard s.phase == .act else { throw RuleError.mustPlayCard }
            let room = s.combatHand(s.activeSide).count < s.rules.combatHandLimit
                && !(s.combatDeck.isEmpty && s.combatDiscard.isEmpty)
            try endTurnEconomy(EndTurnChoice(takeHQ: !room), &s, &events)
            endTurn(&s, &events)
        }

        if s.winner == nil { updateObjectives(&s, &events) }
        s.history.append(command)
        s.log.append(contentsOf: events.map(\.description))
        return events
    }

    // MARK: Internals

    static func actingUnit(_ id: Int, in s: GameState) throws -> BattleUnit {
        guard s.phase == .act else { throw RuleError.mustPlayCard }
        guard let u = s.unit(id), u.side == s.activeSide else { throw RuleError.notYourUnit }
        guard canAct(u, in: s) else { throw RuleError.cannotOrder }
        return u
    }

    static func order(_ id: Int, _ s: inout GameState, _ e: inout [GameEvent]) {
        guard !s.ordered.contains(id), let u = s.unit(id) else { return }
        if let slot = orderSlot(for: u, in: s) { s.orderSectors[id] = slot }
        s.ordered.insert(id)
        e.append(.unitOrdered(id: id))
    }

    static func resolveAttack(_ p: AttackPreview, side: Side, _ s: inout GameState, _ e: inout [GameEvent]) {
        var rolls: [Int] = []
        for _ in 0..<p.dice { rolls.append(s.rng.rollDie()) }
        e.append(.diceRolled(attacker: p.attackerID, target: p.targetID, faces: rolls))
        let o = Dice.score(rolls.map(DieFace.init(roll:)), close: p.deadlyHits,
                           ignoreSoldiers: p.ignoreSoldiers, ignoreFlags: p.ignoreFlags)
        // A mortar Burst also blows away wire in the target hex.
        if s.unit(p.attackerID)?.kind == .mortar, s.map.wire.contains(p.target),
           rolls.contains(where: { DieFace(roll: $0) == .burst }) {
            s.map.wire.remove(p.target)
            e.append(.wireRemoved(hex: p.target))
        }
        if o.hq > 0 {
            s.hq[side, default: 0] += o.hq
            e.append(.hqGained(side: side, amount: o.hq))
        }
        if o.hits > 0, inflict(p.targetID, o.hits, by: side, &s, &e) { return }
        applyRetreats(p.targetID, flags: o.flags, by: side, &s, &e)
    }

    /// Each flag that is not ignored: retreat one hex towards the unit's own baseline (never sideways;
    /// terrain does not stop a retreat). Each hex that cannot be taken costs one figure.
    static func applyRetreats(_ id: Int, flags: Int, by side: Side, _ s: inout GameState, _ e: inout [GameEvent]) {
        for _ in 0..<max(0, flags) {
            guard let t = s.unit(id) else { return }
            let step = t.side.retreatRowStep
            let options = t.position.neighbors().filter {
                $0.row - t.position.row == step && s.map.contains($0) && s.unit(at: $0) == nil
            }
            if let dest = options.max(by: {
                (s.map.rules(at: $0).ignoreSoldiersRanged, -$0.col) < (s.map.rules(at: $1).ignoreSoldiersRanged, -$1.col)
            }) {
                if let i = s.units.firstIndex(where: { $0.id == t.id }) { s.units[i].position = dest }
                e.append(.unitRetreated(id: t.id, from: t.position, to: dest))
            } else {
                e.append(.retreatBlocked(id: t.id))
                if inflict(t.id, 1, by: side, &s, &e) { return }
            }
        }
    }

    // MARK: Victory medals

    /// Whether `side` currently meets an objective's condition.
    static func qualifies(_ o: MedalObjective, _ side: Side, in s: GameState) -> Bool {
        guard o.side == nil || o.side == side else { return false }
        let mine = o.hexes.filter { s.unit(at: $0)?.side == side }.count
        let theirs = o.hexes.filter { s.unit(at: $0)?.side == side.opponent }.count
        let held = o.kind == .majority ? mine > theirs : mine > 0
        guard held else { return false }
        if let r = o.requires, let j = s.objectives.firstIndex(where: { $0.name == r }) {
            return s.objectiveHolders[j] == side
        }
        return true
    }

    private static func claim(_ i: Int, _ side: Side, _ s: inout GameState, _ e: inout [GameEvent]) {
        s.objectiveHolders[i] = side
        s.medals[side, default: 0] += s.objectives[i].value
        e.append(.objectiveTaken(name: s.objectives[i].name, side: side))
    }

    private static func release(_ i: Int, _ s: inout GameState, _ e: inout [GameEvent]) {
        guard let h = s.objectiveHolders[i] else { return }
        s.objectiveHolders[i] = nil
        s.medals[h, default: 0] -= s.objectives[i].value
        e.append(.objectiveLost(name: s.objectives[i].name, side: h))
    }

    /// Re-checks objectives after any change: temporary and majority medals are lost the moment the
    /// condition fails; immediate objectives are taken the moment it is met. Permanent medals stay.
    static func updateObjectives(_ s: inout GameState, _ e: inout [GameEvent]) {
        var changed = true
        var passes = 0
        while changed && passes < 4 {
            changed = false
            passes += 1
            for i in s.objectives.indices {
                let o = s.objectives[i]
                if let h = s.objectiveHolders[i] {
                    if o.kind != .permanent && !qualifies(o, h, in: s) { release(i, &s, &e); changed = true }
                    continue
                }
                guard o.timing == .immediate else { continue }
                let order = o.side.map { [$0] } ?? [s.activeSide, s.activeSide.opponent]
                if let c = order.first(where: { qualifies(o, $0, in: s) }) { claim(i, c, &s, &e); changed = true }
            }
        }
        checkWin(&s, &e)
    }

    /// Start of a turn: start-of-turn objectives the active side now meets are taken.
    static func startOfTurn(_ s: inout GameState, _ e: inout [GameEvent]) {
        guard s.phase != .setup else { return }
        let side = s.activeSide
        for i in s.objectives.indices where s.objectives[i].timing == .startOfTurn && s.objectiveHolders[i] == nil {
            if qualifies(s.objectives[i], side, in: s) { claim(i, side, &s, &e) }
        }
        checkWin(&s, &e)
    }

    static func checkWin(_ s: inout GameState, _ e: inout [GameEvent]) {
        guard s.winner == nil else { return }
        for side in [s.activeSide, s.activeSide.opponent] where s.medalCount(side) >= s.rules.medalsToWin {
            s.winner = side
            e.append(.gameWon(side: side))
            return
        }
    }

    /// Returns true if the unit was destroyed.
    /// Returns true if the unit was destroyed.
    @discardableResult
    static func inflict(_ id: Int, _ hits: Int, by side: Side, _ s: inout GameState, _ e: inout [GameEvent]) -> Bool {
        guard let i = s.units.firstIndex(where: { $0.id == id }) else { return true }
        s.units[i].strength -= hits
        let remaining = max(0, s.units[i].strength)
        e.append(.unitHit(id: id, hits: hits, remaining: remaining))
        guard remaining == 0 else { return false }
        let victim = s.units.remove(at: i)
        // The medal goes to the victim's opponent (artillery can hit friendly units).
        let gainer = victim.side.opponent
        s.medals[gainer, default: 0] += 1
        e.append(.unitDestroyed(id: id, by: gainer))
        if !s.units.contains(where: { $0.side == victim.side }) && s.winner == nil {
            s.winner = gainer
            e.append(.gameWon(side: gainer))
        }
        checkWin(&s, &e)
        return true
    }

    /// Phase 5: discard the command card and draw (Recon: draw two and keep one), then pass the turn.
    static func endTurn(_ s: inout GameState, _ e: inout [GameEvent]) {
        let side = s.activeSide
        let recon = s.activeCard.map { $0.definitionID.hasPrefix("recon_") && $0.definitionID != "recon_in_force" } ?? false
        if let c = s.activeCard { s.commandDiscard.append(c) }
        s.activeCard = nil
        s.ordered = []
        s.orderSectors = [:]
        s.pendingAdvance = nil
        s.battleFury = []
        s.moved = [:]
        s.attacked = []
        s.effects = []
        s.attackCount = [:]
        s.artilleryFired = false
        s.combatPlayedOnOwnTurn = false
        s.combatPlayedOnEnemyTurn = false
        s.pendingReaction = nil
        if recon {
            var drawn: [CommandCard] = []
            for _ in 0..<2 { if let c = drawCommandCard(&s) { drawn.append(c) } }
            if drawn.count == 2 {
                s.pendingReconDraw = drawn
                e.append(.reconDraw(side: side))
                return          // the turn passes once the player keeps a card
            }
            s.hands[side, default: []].append(contentsOf: drawn)
        }
        while s.hand(side).count < s.rules.handLimit(for: side), let c = drawCommandCard(&s) {
            s.hands[side, default: []].append(c)
        }
        passTurn(&s, &e)
    }

    static func drawCommandCard(_ s: inout GameState) -> CommandCard? {
        if s.commandDeck.isEmpty {
            s.commandDeck = s.commandDiscard
            s.commandDiscard = []
            s.rng.shuffle(&s.commandDeck)
        }
        return s.commandDeck.isEmpty ? nil : s.commandDeck.removeFirst()
    }

    static func passTurn(_ s: inout GameState, _ e: inout [GameEvent]) {
        let side = s.activeSide
        e.append(.turnEnded(side: side))
        s.activeSide = side.opponent
        if s.activeSide == s.rules.firstSide { s.turn += 1 }
        s.phase = .playCard
        startOfTurn(&s, &e)
    }

    // MARK: Attacks and combat cards

    static func performAttack(_ uid: Int, _ tid: Int, card: CombatCard?, _ s: inout GameState, _ events: inout [GameEvent]) throws {
        let u = try actingUnit(uid, in: s)
        let isFury = s.attacked.contains(uid) && s.battleFury.contains(uid)
        let again = barrageSecondAttack(u, in: s)
        guard isFury || again || !s.attacked.contains(uid) else { throw RuleError.alreadyAttacked }
        guard isFury || again || (s.moved[uid] ?? 0) <= u.kind.def.moveAndFire else { throw RuleError.movedTooFar }
        guard let t = s.unit(tid), t.side != u.side else { throw RuleError.illegalTarget }
        let range = u.position.distance(to: t.position)
        guard range >= 1, range <= u.kind.def.range, !isFury || range == 1 else { throw RuleError.illegalTarget }
        if again && !isFury && u.kind == .mortar && range == 1 { throw RuleError.illegalTarget }
        if range > 1 && !adjacentEnemies(of: u, in: s).isEmpty { throw RuleError.mustCloseCombat }
        guard let p = preview(attacker: u, target: t, in: s, modifiers: AttackModifiers.forCard(card?.effect)) else { throw RuleError.noLineOfSight }
        order(uid, &s, &events)
        s.attacked.insert(uid)
        s.attackCount[uid, default: 0] += 1
        s.battleFury.remove(uid)
        let defenderStart = t.position
        resolveAttack(p, side: u.side, &s, &events)
        // Gaining Ground: after a close combat that empties the defender's hex, the attacker may advance.
        if p.isClose, s.winner == nil, let a = s.unit(uid), a.kind.def.canGainGround,
           s.unit(at: p.target) == nil,
           !((s.moved[uid] ?? 0) > 0 && s.map.rules(at: a.position).stopsMovement) {
            s.pendingAdvance = PendingAdvance(unitID: uid, to: p.target, battleFury: !isFury)
            events.append(.advanceOffered(id: uid, to: p.target))
        }
        offerReaction(defenderID: tid, defenderStart: defenderStart, attackerID: uid, close: p.isClose, &s, &events)
    }

    /// After an attack, the defender may respond if it held its ground and holds a matching card.
    static func offerReaction(defenderID: Int, defenderStart: HexCoord, attackerID: Int, close: Bool,
                                      _ s: inout GameState, _ e: inout [GameEvent]) {
        guard s.winner == nil, !s.combatPlayedOnEnemyTurn,
              let d = s.unit(defenderID), d.position == defenderStart,
              let a = s.unit(attackerID) else { return }
        let effect: CombatEffect = close ? .buttAndBayonet : .returnFire
        guard let card = s.combatHand(d.side).first(where: { $0.effect == effect }),
              s.hqCount(d.side) >= card.hqCost else { return }
        if !close {
            // Return fire needs range and sight, and the firer must not be next to an enemy.
            guard adjacentEnemies(of: d, in: s).isEmpty, preview(attacker: d, target: a, in: s) != nil else { return }
        } else {
            guard d.position.distance(to: a.position) == 1 else { return }
        }
        s.pendingReaction = PendingReaction(side: d.side, defenderID: d.id, attackerID: a.id,
                                            kind: close ? .battleBack : .returnFire, cardID: card.id)
        e.append(.reactionOffered(side: d.side, defender: d.id))
    }

    static func combatCardInHand(_ id: String, side: Side, in s: GameState) throws -> CombatCard {
        guard let c = s.combatHand(side).first(where: { $0.id == id }) else { throw RuleError.notInHand }
        return c
    }

    /// Pay a card's HQ and move it from hand to the shared discard pile.
    static func spendCombatCard(_ card: CombatCard, side: Side, _ s: inout GameState, _ e: inout [GameEvent]) {
        s.hq[side, default: 0] -= card.hqCost
        s.combatHands[side] = s.combatHand(side).filter { $0.id != card.id }
        s.combatDiscard.append(card)
        e.append(.combatCardPlayed(side: side, card: card.name))
    }

    /// Whether a "with your command card" card may be played right now (before any unit is ordered).
    public static func canPlayWithCommand(in s: GameState) -> Bool {
        s.winner == nil && s.phase == .act && s.ordered.isEmpty && s.moved.isEmpty && s.attacked.isEmpty
            && !s.combatPlayedOnOwnTurn && s.pendingAdvance == nil && s.pendingReaction == nil
    }

    /// Valid targets for a targeting card (empty if it takes no target).
    public static func combatTargets(_ card: CombatCard, in s: GameState) -> [BattleUnit] {
        switch card.effect {
        case .threeOnAMatch: return s.units.filter { $0.side != s.activeSide }
        case .physician: return s.units.filter { $0.side == s.activeSide && $0.strength < $0.kind.def.maxStrength }
        case .stretcherBearer: return s.units
        default: return []
        }
    }

    static func playWithCommand(_ cardID: String, targetID: Int?, _ s: inout GameState, _ e: inout [GameEvent]) throws {
        let side = s.activeSide
        let card = try combatCardInHand(cardID, side: side, in: s)
        guard card.timing == .withCommand else { throw RuleError.wrongTiming }
        guard !s.combatPlayedOnOwnTurn else { throw RuleError.combatCardAlreadyPlayed }
        guard canPlayWithCommand(in: s) else { throw RuleError.wrongTiming }
        guard s.hqCount(side) >= card.hqCost else { throw RuleError.notEnoughHQ }
        var target: BattleUnit?
        if card.effect.targetsUnit {
            guard let tid = targetID, let t = s.unit(tid), combatTargets(card, in: s).contains(where: { $0.id == tid })
            else { throw RuleError.invalidTarget }
            target = t
        }
        if card.effect == .messengerPigeons {
            guard let c = s.activeCard, c.sectors.count == 1, c.count < 99, !c.perSector else { throw RuleError.wrongTiming }
        }
        if card.effect == .physician {
            guard s.hqCount(side) >= card.hqCost + 1 else { throw RuleError.notEnoughHQ }
        }
        spendCombatCard(card, side: side, &s, &e)
        s.combatPlayedOnOwnTurn = true

        switch card.effect {
        case .machineGunBarrage, .mortarBarrage, .messengerPigeons, .gasAttack:
            s.effects.insert(card.effect)
        case .threeOnAMatch:
            guard let t = target else { break }
            let roll = s.rng.rollDie()
            e.append(.combatCardRolled(card: card.name, target: t.id, faces: [roll]))
            let face = DieFace(roll: roll)
            if face == .soldier || face == .burst { _ = inflict(t.id, 1, by: side, &s, &e) }
        case .physician:
            guard let t = target, let i = s.units.firstIndex(where: { $0.id == t.id }) else { break }
            let missing = t.kind.def.maxStrength - t.strength
            let healed = min(missing, s.hqCount(side))
            s.hq[side, default: 0] -= healed
            s.units[i].strength += healed
            e.append(.unitRecovered(id: t.id, figures: healed))
        case .stretcherBearer:
            guard let t = target else { break }
            s.units.removeAll { $0.id == t.id }
            e.append(.unitRemoved(id: t.id))
        default:
            break
        }
    }

    /// End-of-turn combat-card economy: draw a card or take HQ (Improved Logistics: 4), and
    /// optionally turn in one card for 1 HQ if no combat card was played this turn.
    static func endTurnEconomy(_ c: EndTurnChoice, _ s: inout GameState, _ e: inout [GameEvent]) throws {
        let side = s.activeSide
        if let turnIn = c.turnInCardID {
            guard !s.combatPlayedOnOwnTurn, c.logisticsCardID == nil else { throw RuleError.combatCardAlreadyPlayed }
            let card = try combatCardInHand(turnIn, side: side, in: s)
            s.combatHands[side] = s.combatHand(side).filter { $0.id != card.id }
            s.combatDiscard.append(card)
            s.hq[side, default: 0] += 1
            e.append(.cardTurnedIn(side: side))
        }
        if c.takeHQ {
            var amount = 2
            if let lid = c.logisticsCardID {
                let card = try combatCardInHand(lid, side: side, in: s)
                guard card.effect == .improvedLogistics else { throw RuleError.wrongTiming }
                guard !s.combatPlayedOnOwnTurn else { throw RuleError.combatCardAlreadyPlayed }
                spendCombatCard(card, side: side, &s, &e)
                s.combatPlayedOnOwnTurn = true
                amount = 4
            }
            s.hq[side, default: 0] += amount
            e.append(.hqTaken(side: side, amount: amount))
        } else {
            guard s.combatHand(side).count < s.rules.combatHandLimit else { throw RuleError.handFull }
            if drawCombatCard(for: side, &s) { e.append(.combatCardDrawn(side: side)) }
        }
    }

    /// Draw one combat card (reshuffling the discard pile if the deck is empty). Returns false if none left.
    @discardableResult
    static func drawCombatCard(for side: Side, _ s: inout GameState) -> Bool {
        if s.combatDeck.isEmpty {
            s.combatDeck = s.combatDiscard
            s.combatDiscard = []
            s.rng.shuffle(&s.combatDeck)
        }
        guard !s.combatDeck.isEmpty, s.combatHand(side).count < s.rules.combatHandLimit else { return false }
        s.combatHands[side, default: []].append(s.combatDeck.removeFirst())
        return true
    }
}
