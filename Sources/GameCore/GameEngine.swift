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
        for (i, p) in scenario.units.enumerated() {
            units.append(BattleUnit(id: i + 1, side: p.side, kind: p.kind,
                              position: HexCoord(p.col, p.row),
                              strength: p.strength ?? p.kind.def.maxStrength))
        }
        var decks: [Side: [CommandCard]] = [:]
        var hands: [Side: [CommandCard]] = [:]
        for side in Side.allCases {
            var deck = CardLibrary.makeDeck(from: cards)
            rng.shuffle(&deck)
            let n = min(scenario.handSize, deck.count)
            hands[side] = Array(deck.prefix(n))
            decks[side] = Array(deck.dropFirst(n))
        }
        var state = GameState(
            scenarioName: scenario.name, map: scenario.makeMap(), units: units,
            rules: MatchRules(handSize: scenario.handSize, medalsToWin: scenario.medalsToWin, firstSide: scenario.firstSide),
            activeSide: scenario.firstSide, turn: 1, phase: .playCard,
            hands: hands, decks: decks, discards: [.british: [], .german: []],
            activeCard: nil, ordered: [], orderSectors: [:], moved: [:], attacked: [],
            medals: [.british: 0, .german: 0],
            hq: [.british: scenario.startingHQ ?? 0, .german: scenario.startingHQ ?? 0], rng: rng,
            log: ["Battle begins: \(scenario.name)."], history: [], seed: seed, winner: nil)
        // One shared combat deck; each side starts with the scenario's number of cards.
        var combatDeck = CombatLibrary.makeDeck(from: combatCards)
        state.rng.shuffle(&combatDeck)
        state.combatDeck = combatDeck
        for side in Side.allCases {
            for _ in 0..<(scenario.startingCombatCards ?? 2) { drawCombatCard(for: side, &state) }
        }
        state.objectives = scenario.objectiveHexes ?? []
        var ignored: [GameEvent] = []
        updateObjectives(&state, &ignored)
        return state
    }

    // MARK: Queries (used by UI and AI; never mutate)

    public static func canAct(_ u: BattleUnit, in s: GameState) -> Bool {
        guard s.winner == nil, s.phase == .act, u.side == s.activeSide, s.activeCard != nil else { return false }
        if s.ordered.contains(u.id) { return true }
        return orderSlot(for: u, in: s) != nil
    }

    /// The card sector a new order for `u` would use, or nil if the card can't order it.
    /// Per-sector cards (e.g. one unit in each sector) track capacity per sector; a unit on a
    /// hex shared by two sectors uses whichever still has capacity.
    public static func orderSlot(for u: BattleUnit, in s: GameState) -> Sector? {
        guard let card = s.activeCard else { return nil }
        let mine = card.sectors.filter { $0.contains(col: u.position.col, mapWidth: s.map.width, for: u.side) }
        if card.perSector {
            return mine.first { sec in s.orderSectors.values.filter { $0 == sec }.count < card.count }
        }
        let used = s.orderSectors.values.filter { card.sectors.contains($0) }.count
        if used < card.count, let first = mine.first { return first }
        // Messenger Pigeons: with a single-section Recon/Probe/Attack card, 1 extra unit in each other section.
        if s.effects.contains(.messengerPigeons), card.sectors.count == 1, card.count < 99 {
            let others = Sector.allCases.filter { !card.sectors.contains($0) && $0.contains(col: u.position.col, mapWidth: s.map.width, for: u.side) }
            return others.first { sec in !s.orderSectors.values.contains(sec) }
        }
        return nil
    }

    public static func eligibleUnits(in s: GameState) -> [BattleUnit] {
        s.units.filter { canAct($0, in: s) }
    }

    /// Reachable hexes and their movement cost.
    public static func legalMoves(for unitID: Int, in s: GameState) -> [HexCoord: Int] {
        guard let u = s.unit(unitID), canAct(u, in: s), s.attacked.isEmpty,
              s.moved[u.id] == nil else { return [:] }
        // Machine Gun Barrage: the barraging machine guns stay put.
        if u.kind == .machineGun && s.effects.contains(.machineGunBarrage) { return [:] }
        let allowance = u.kind.def.moveAllowance
        var best: [HexCoord: Int] = [:]
        var frontier: [(HexCoord, Int)] = [(u.position, 0)]
        while !frontier.isEmpty {
            let (p, cost) = frontier.removeFirst()
            if p != u.position && s.map.terrain(at: p).rules.stopsMovement { continue }
            for n in p.neighbors() where s.map.contains(n) && s.unit(at: n) == nil {
                let nc = cost + s.map.terrain(at: n).rules.moveCost
                guard nc <= allowance else { continue }
                if let b = best[n], b <= nc { continue }
                best[n] = nc
                frontier.append((n, nc))
            }
        }
        return best
    }

    public static func lineOfSight(from a: HexCoord, to b: HexCoord, in s: GameState) -> Bool {
        let path = a.line(to: b)
        guard path.count > 2 else { return true }
        for h in path.dropFirst().dropLast() {
            if s.map.terrain(at: h).rules.blocksLOS || s.unit(at: h) != nil { return false }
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
        let here = s.map.terrain(at: attacker.position).rules
        let penalty = (s.moved[attacker.id] ?? 0) > 0 ? here.attackerPenalty : 0
        guard base - penalty > 0 else { return nil }
        // Combat card bonuses.
        var notes = m.notes
        var bonus = m.extraDice + (close ? m.extraCloseDice : 0)
        let ownTurn = attacker.side == s.activeSide
        if ownTurn && s.effects.contains(.machineGunBarrage) && attacker.kind == .machineGun { bonus += 1; notes.append("Machine Gun Barrage: +1 die.") }
        if ownTurn && s.effects.contains(.mortarBarrage) && attacker.kind == .mortar { bonus += 1; notes.append("Mortar Barrage: +1 die.") }
        let dice = base - penalty + bonus
        let t = s.map.terrain(at: target.position).rules
        var ignoreS = close ? t.ignoreSoldiersClose : t.ignoreSoldiersRanged
        var ignoreF = close ? t.ignoreFlagsClose : t.ignoreFlagsRanged
        // Hill: close combat launched from an adjacent hill gets no hill protection for the defender.
        if close && s.map.terrain(at: target.position) == .hills && s.map.terrain(at: attacker.position) == .hills { ignoreS = 0 }
        if m.flagsCannotBeIgnored { ignoreF = 0 }
        if ownTurn && !close && s.effects.contains(.gasAttack) && ignoreF > 0 { ignoreF = 0; notes.append("Gas Attack: target cannot ignore flags.") }
        let (eh, rc, ec) = Dice.odds(dice: dice, close: close, ignoreSoldiers: ignoreS, ignoreFlags: ignoreF, strength: target.strength)
        return AttackPreview(attackerID: attacker.id, targetID: target.id, target: target.position, range: range,
                             isClose: close, baseDice: base, attackerPenalty: penalty, dice: dice,
                             ignoreSoldiers: ignoreS, ignoreFlags: ignoreF, targetStrength: target.strength,
                             expectedHits: eh, retreatChance: rc, eliminationChance: ec, cardNotes: notes)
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

    public static func attackOptions(for unitID: Int, in s: GameState,
                                     modifiers: AttackModifiers = AttackModifiers()) -> [AttackPreview] {
        guard s.pendingAdvance == nil, s.pendingReaction == nil, let u = s.unit(unitID), canAct(u, in: s) else { return [] }
        let fury = s.battleFury.contains(u.id)
        let again = barrageSecondAttack(u, in: s)
        guard fury || again || (!s.attacked.contains(u.id) && (s.moved[u.id] ?? 0) <= u.kind.def.moveAndFire) else { return [] }
        let adjacent = adjacentEnemies(of: u, in: s)
        // Battle Fury is a close combat only.
        let candidates = (adjacent.isEmpty && !fury) ? s.units.filter { $0.side != u.side } : adjacent
        var options = candidates.compactMap { preview(attacker: u, target: $0, in: s, modifiers: modifiers) }
        // Mortar Barrage's second attack must be ranged.
        if again && u.kind == .mortar { options = options.filter { !$0.isClose } }
        return options
    }

    // MARK: Commands

    @discardableResult
    public static func apply(_ command: Command, to s: inout GameState) throws -> [GameEvent] {
        guard s.winner == nil else { throw RuleError.gameOver }
        var events: [GameEvent] = []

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
            case .advance, .holdGround: break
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
            guard s.attacked.isEmpty else { throw RuleError.battleStarted }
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
            if pa.battleFury { s.battleFury.insert(uid) }
            s.pendingAdvance = nil
            events.append(.unitAdvanced(id: uid, from: from, to: pa.to, battleFury: pa.battleFury))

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

    private static func actingUnit(_ id: Int, in s: GameState) throws -> BattleUnit {
        guard s.phase == .act else { throw RuleError.mustPlayCard }
        guard let u = s.unit(id), u.side == s.activeSide else { throw RuleError.notYourUnit }
        guard canAct(u, in: s) else { throw RuleError.cannotOrder }
        return u
    }

    private static func order(_ id: Int, _ s: inout GameState, _ e: inout [GameEvent]) {
        guard !s.ordered.contains(id), let u = s.unit(id) else { return }
        if let slot = orderSlot(for: u, in: s) { s.orderSectors[id] = slot }
        s.ordered.insert(id)
        e.append(.unitOrdered(id: id))
    }

    private static func resolveAttack(_ p: AttackPreview, side: Side, _ s: inout GameState, _ e: inout [GameEvent]) {
        var rolls: [Int] = []
        for _ in 0..<p.dice { rolls.append(s.rng.rollDie()) }
        e.append(.diceRolled(attacker: p.attackerID, target: p.targetID, faces: rolls))
        let o = Dice.score(rolls.map(DieFace.init(roll:)), close: p.isClose,
                           ignoreSoldiers: p.ignoreSoldiers, ignoreFlags: p.ignoreFlags)
        if o.hq > 0 {
            s.hq[side, default: 0] += o.hq
            e.append(.hqGained(side: side, amount: o.hq))
        }
        if o.hits > 0, inflict(p.targetID, o.hits, by: side, &s, &e) { return }
        // Each remaining flag: retreat one hex towards own baseline (never sideways);
        // each hex that cannot be taken costs one figure.
        for _ in 0..<o.flags {
            guard let t = s.unit(p.targetID) else { return }
            let step = t.side.retreatRowStep
            let options = t.position.neighbors().filter {
                $0.row - t.position.row == step && s.map.contains($0) && s.unit(at: $0) == nil
            }
            if let dest = options.max(by: {
                (s.map.terrain(at: $0).rules.ignoreSoldiersRanged, -$0.col) < (s.map.terrain(at: $1).rules.ignoreSoldiersRanged, -$1.col)
            }) {
                if let i = s.units.firstIndex(where: { $0.id == t.id }) { s.units[i].position = dest }
                e.append(.unitRetreated(id: t.id, from: t.position, to: dest))
            } else {
                e.append(.retreatBlocked(id: t.id))
                if inflict(t.id, 1, by: side, &s, &e) { return }
            }
        }
    }

    /// Re-evaluates objective medals after any change of position. Temporary medals follow the
    /// occupant; permanent medals stay with the first side to claim them.
    static func updateObjectives(_ s: inout GameState, _ e: inout [GameEvent]) {
        for (i, o) in s.objectives.enumerated() {
            let holder = s.objectiveHolders[i]
            var claimant: Side? = nil
            if let occ = s.unit(at: o.coord), o.side == nil || o.side == occ.side { claimant = occ.side }
            if holder == claimant || (o.permanent && holder != nil) { continue }
            if let h = holder {
                s.medals[h, default: 0] -= 1
                e.append(.objectiveLost(name: o.name, side: h))
            }
            if let c = claimant {
                s.medals[c, default: 0] += 1
                e.append(.objectiveTaken(name: o.name, side: c))
            }
            s.objectiveHolders[i] = claimant
        }
        for side in [s.activeSide, s.activeSide.opponent] where s.winner == nil && s.medalCount(side) >= s.rules.medalsToWin {
            s.winner = side
            e.append(.gameWon(side: side))
        }
    }

    /// Returns true if the unit was destroyed.
    private static func inflict(_ id: Int, _ hits: Int, by side: Side, _ s: inout GameState, _ e: inout [GameEvent]) -> Bool {
        guard let i = s.units.firstIndex(where: { $0.id == id }) else { return true }
        s.units[i].strength -= hits
        let remaining = max(0, s.units[i].strength)
        e.append(.unitHit(id: id, hits: hits, remaining: remaining))
        guard remaining == 0 else { return false }
        s.units.remove(at: i)
        s.medals[side, default: 0] += 1
        e.append(.unitDestroyed(id: id, by: side))
        if s.medalCount(side) >= s.rules.medalsToWin || !s.units.contains(where: { $0.side == side.opponent }) {
            s.winner = side
            e.append(.gameWon(side: side))
        }
        return true
    }

    private static func endTurn(_ s: inout GameState, _ e: inout [GameEvent]) {
        let side = s.activeSide
        if let c = s.activeCard { s.discards[side, default: []].append(c) }
        s.activeCard = nil
        s.ordered = []
        s.orderSectors = [:]
        s.pendingAdvance = nil
        s.battleFury = []
        s.moved = [:]
        s.attacked = []
        s.effects = []
        s.attackCount = [:]
        s.combatPlayedOnOwnTurn = false
        s.combatPlayedOnEnemyTurn = false
        s.pendingReaction = nil
        var hand = s.hand(side)
        var deck = s.decks[side] ?? []
        while hand.count < s.rules.handSize {
            if deck.isEmpty {
                deck = s.discards[side] ?? []
                s.discards[side] = []
                s.rng.shuffle(&deck)
                if deck.isEmpty { break }
            }
            hand.append(deck.removeFirst())
        }
        s.hands[side] = hand
        s.decks[side] = deck
        e.append(.turnEnded(side: side))
        s.activeSide = side.opponent
        if s.activeSide == s.rules.firstSide { s.turn += 1 }
        s.phase = .playCard
    }

    // MARK: Attacks and combat cards

    private static func performAttack(_ uid: Int, _ tid: Int, card: CombatCard?, _ s: inout GameState, _ events: inout [GameEvent]) throws {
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
           !((s.moved[uid] ?? 0) > 0 && s.map.terrain(at: a.position).rules.stopsMovement) {
            s.pendingAdvance = PendingAdvance(unitID: uid, to: p.target, battleFury: !isFury)
            events.append(.advanceOffered(id: uid, to: p.target))
        }
        offerReaction(defenderID: tid, defenderStart: defenderStart, attackerID: uid, close: p.isClose, &s, &events)
    }

    /// After an attack, the defender may respond if it held its ground and holds a matching card.
    private static func offerReaction(defenderID: Int, defenderStart: HexCoord, attackerID: Int, close: Bool,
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

    private static func combatCardInHand(_ id: String, side: Side, in s: GameState) throws -> CombatCard {
        guard let c = s.combatHand(side).first(where: { $0.id == id }) else { throw RuleError.notInHand }
        return c
    }

    /// Pay a card's HQ and move it from hand to the shared discard pile.
    private static func spendCombatCard(_ card: CombatCard, side: Side, _ s: inout GameState, _ e: inout [GameEvent]) {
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

    private static func playWithCommand(_ cardID: String, targetID: Int?, _ s: inout GameState, _ e: inout [GameEvent]) throws {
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
    private static func endTurnEconomy(_ c: EndTurnChoice, _ s: inout GameState, _ e: inout [GameEvent]) throws {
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
