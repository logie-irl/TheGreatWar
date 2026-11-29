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

    public var notes: [String] {
        var n: [String] = [isClose ? "Close combat: Soldier, Burst and Deadly hit." : "Ranged fire: Soldier and Burst hit."]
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
                               cards: [CardDefinition] = CardLibrary.standard) -> GameState {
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
        return s.ordered.count < card.count ? mine.first : nil
    }

    public static func eligibleUnits(in s: GameState) -> [BattleUnit] {
        s.units.filter { canAct($0, in: s) }
    }

    /// Reachable hexes and their movement cost.
    public static func legalMoves(for unitID: Int, in s: GameState) -> [HexCoord: Int] {
        guard let u = s.unit(unitID), canAct(u, in: s), s.attacked.isEmpty,
              s.moved[u.id] == nil else { return [:] }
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

    public static func preview(attacker: BattleUnit, target: BattleUnit, in s: GameState) -> AttackPreview? {
        let def = attacker.kind.def
        let range = attacker.position.distance(to: target.position)
        guard target.side != attacker.side, range >= 1, range <= def.range,
              range == 1 || !def.needsLOS || lineOfSight(from: attacker.position, to: target.position, in: s) else { return nil }
        let close = range == 1
        let base = def.diceByRange[range - 1]
        let here = s.map.terrain(at: attacker.position).rules
        let penalty = (s.moved[attacker.id] ?? 0) > 0 ? here.attackerPenalty : 0
        let dice = max(0, base - penalty)
        guard dice > 0 else { return nil }
        let t = s.map.terrain(at: target.position).rules
        var ignoreS = close ? t.ignoreSoldiersClose : t.ignoreSoldiersRanged
        let ignoreF = close ? t.ignoreFlagsClose : t.ignoreFlagsRanged
        // Hill: close combat launched from an adjacent hill gets no hill protection for the defender.
        if close && s.map.terrain(at: target.position) == .hills && s.map.terrain(at: attacker.position) == .hills { ignoreS = 0 }
        let (eh, rc, ec) = Dice.odds(dice: dice, close: close, ignoreSoldiers: ignoreS, ignoreFlags: ignoreF, strength: target.strength)
        return AttackPreview(attackerID: attacker.id, targetID: target.id, target: target.position, range: range,
                             isClose: close, baseDice: base, attackerPenalty: penalty, dice: dice,
                             ignoreSoldiers: ignoreS, ignoreFlags: ignoreF, targetStrength: target.strength,
                             expectedHits: eh, retreatChance: rc, eliminationChance: ec)
    }

    public static func adjacentEnemies(of u: BattleUnit, in s: GameState) -> [BattleUnit] {
        s.units.filter { $0.side != u.side && $0.position.distance(to: u.position) == 1 }
    }

    public static func attackOptions(for unitID: Int, in s: GameState) -> [AttackPreview] {
        guard s.pendingAdvance == nil, let u = s.unit(unitID), canAct(u, in: s) else { return [] }
        let fury = s.battleFury.contains(u.id)
        guard fury || (!s.attacked.contains(u.id) && (s.moved[u.id] ?? 0) <= u.kind.def.moveAndFire) else { return [] }
        let adjacent = adjacentEnemies(of: u, in: s)
        // Battle Fury is a close combat only.
        let candidates = (adjacent.isEmpty && !fury) ? s.units.filter { $0.side != u.side } : adjacent
        return candidates.compactMap { preview(attacker: u, target: $0, in: s) }
    }

    // MARK: Commands

    @discardableResult
    public static func apply(_ command: Command, to s: inout GameState) throws -> [GameEvent] {
        guard s.winner == nil else { throw RuleError.gameOver }
        var events: [GameEvent] = []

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
            let u = try actingUnit(uid, in: s)
            let isFury = s.attacked.contains(uid) && s.battleFury.contains(uid)
            guard isFury || !s.attacked.contains(uid) else { throw RuleError.alreadyAttacked }
            guard isFury || (s.moved[uid] ?? 0) <= u.kind.def.moveAndFire else { throw RuleError.movedTooFar }
            guard let t = s.unit(tid), t.side != u.side else { throw RuleError.illegalTarget }
            let range = u.position.distance(to: t.position)
            guard range >= 1, range <= u.kind.def.range, !isFury || range == 1 else { throw RuleError.illegalTarget }
            if range > 1 && !adjacentEnemies(of: u, in: s).isEmpty { throw RuleError.mustCloseCombat }
            guard let p = preview(attacker: u, target: t, in: s) else { throw RuleError.noLineOfSight }
            order(uid, &s, &events)
            s.attacked.insert(uid)
            s.battleFury.remove(uid)
            resolveAttack(p, side: u.side, &s, &events)
            // Gaining Ground: after a close combat that empties the defender's hex, the attacker may advance.
            if p.isClose, s.winner == nil, let a = s.unit(uid), a.kind.def.canGainGround,
               s.unit(at: p.target) == nil,
               !((s.moved[uid] ?? 0) > 0 && s.map.terrain(at: a.position).rules.stopsMovement) {
                s.pendingAdvance = PendingAdvance(unitID: uid, to: p.target, battleFury: !isFury)
                events.append(.advanceOffered(id: uid, to: p.target))
            }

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
            guard s.phase == .act else { throw RuleError.mustPlayCard }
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
}
