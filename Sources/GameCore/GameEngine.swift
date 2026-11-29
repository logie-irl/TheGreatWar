import Foundation

public struct AttackPreview: Sendable, Hashable {
    public let attackerID: Int
    public let targetID: Int
    public let target: HexCoord
    public let range: Int
    public let baseDice: Int
    public let terrainReduction: Int
    public let dice: Int
    public let targetStrength: Int
    public var expectedHits: Double { Double(dice) * Dice.hitChance }
    public var retreatChance: Double { 1 - pow(1 - Dice.flagChance, Double(dice)) }
}

/// Placeholder die: faces 1-2 hit, 3 retreat flag, 4-6 miss. See RULES_IMPLEMENTATION.md.
public enum Dice {
    public static let hitChance = 2.0 / 6.0
    public static let flagChance = 1.0 / 6.0
    public static func isHit(_ f: Int) -> Bool { f <= 2 }
    public static func isFlag(_ f: Int) -> Bool { f == 3 }
}

/// The deterministic rules engine. The only way to change a GameState.
public enum GameEngine {

    // MARK: Setup

    public static func newGame(scenario: ScenarioDefinition, seed: UInt64,
                               cards: [CardDefinition] = CardLibrary.standard) -> GameState {
        var rng = SeededRNG(seed: seed)
        var units: [Unit] = []
        for (i, p) in scenario.units.enumerated() {
            units.append(Unit(id: i + 1, side: p.side, kind: p.kind,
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
        return GameState(
            scenarioName: scenario.name, map: scenario.makeMap(), units: units,
            rules: MatchRules(handSize: scenario.handSize, medalsToWin: scenario.medalsToWin, firstSide: scenario.firstSide),
            activeSide: scenario.firstSide, turn: 1, phase: .playCard,
            hands: hands, decks: decks, discards: [.british: [], .german: []],
            activeCard: nil, ordered: [], moved: [:], attacked: [],
            medals: [.british: 0, .german: 0], rng: rng,
            log: ["Battle begins: \(scenario.name)."], history: [], seed: seed, winner: nil)
    }

    // MARK: Queries (used by UI and AI; never mutate)

    public static func canAct(_ u: Unit, in s: GameState) -> Bool {
        guard s.winner == nil, s.phase == .act, u.side == s.activeSide, let card = s.activeCard else { return false }
        if s.ordered.contains(u.id) { return true }
        guard s.ordered.count < card.count else { return false }
        return card.sectors.contains { $0.contains(col: u.position.col, mapWidth: s.map.width) }
    }

    public static func eligibleUnits(in s: GameState) -> [Unit] {
        s.units.filter { canAct($0, in: s) }
    }

    /// Reachable hexes and their movement cost.
    public static func legalMoves(for unitID: Int, in s: GameState) -> [HexCoord: Int] {
        guard let u = s.unit(unitID), canAct(u, in: s),
              s.moved[u.id] == nil, !s.attacked.contains(u.id) else { return [:] }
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

    public static func preview(attacker: Unit, target: Unit, in s: GameState) -> AttackPreview? {
        let def = attacker.kind.def
        let range = attacker.position.distance(to: target.position)
        guard target.side != attacker.side, range >= 1, range <= def.range,
              lineOfSight(from: attacker.position, to: target.position, in: s) else { return nil }
        let base = def.diceByRange[range - 1]
        let red = s.map.terrain(at: target.position).rules.defenseReduction
        return AttackPreview(attackerID: attacker.id, targetID: target.id, target: target.position,
                             range: range, baseDice: base, terrainReduction: red,
                             dice: max(1, base - red), targetStrength: target.strength)
    }

    public static func attackOptions(for unitID: Int, in s: GameState) -> [AttackPreview] {
        guard let u = s.unit(unitID), canAct(u, in: s),
              !s.attacked.contains(u.id), (s.moved[u.id] ?? 0) <= 1 else { return [] }
        return s.units.compactMap { t in t.side == u.side ? nil : preview(attacker: u, target: t, in: s) }
    }

    // MARK: Commands

    @discardableResult
    public static func apply(_ command: Command, to s: inout GameState) throws -> [GameEvent] {
        guard s.winner == nil else { throw RuleError.gameOver }
        var events: [GameEvent] = []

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
            guard s.moved[uid] == nil else { throw RuleError.alreadyMoved }
            guard !s.attacked.contains(uid) else { throw RuleError.alreadyAttacked }
            guard let cost = legalMoves(for: uid, in: s)[to] else { throw RuleError.illegalMove }
            order(uid, &s, &events)
            if let i = s.units.firstIndex(where: { $0.id == uid }) { s.units[i].position = to }
            s.moved[uid] = cost
            events.append(.unitMoved(id: uid, from: u.position, to: to))

        case .attack(let uid, let tid):
            let u = try actingUnit(uid, in: s)
            guard !s.attacked.contains(uid) else { throw RuleError.alreadyAttacked }
            guard (s.moved[uid] ?? 0) <= 1 else { throw RuleError.movedTooFar }
            guard let t = s.unit(tid), t.side != u.side else { throw RuleError.illegalTarget }
            let range = u.position.distance(to: t.position)
            guard range >= 1, range <= u.kind.def.range else { throw RuleError.illegalTarget }
            guard let p = preview(attacker: u, target: t, in: s) else { throw RuleError.noLineOfSight }
            order(uid, &s, &events)
            s.attacked.insert(uid)
            resolveAttack(p, side: u.side, &s, &events)

        case .endTurn:
            guard s.phase == .act else { throw RuleError.mustPlayCard }
            endTurn(&s, &events)
        }

        s.history.append(command)
        s.log.append(contentsOf: events.map(\.description))
        return events
    }

    // MARK: Internals

    private static func actingUnit(_ id: Int, in s: GameState) throws -> Unit {
        guard s.phase == .act else { throw RuleError.mustPlayCard }
        guard let u = s.unit(id), u.side == s.activeSide else { throw RuleError.notYourUnit }
        guard canAct(u, in: s) else { throw RuleError.cannotOrder }
        return u
    }

    private static func order(_ id: Int, _ s: inout GameState, _ e: inout [GameEvent]) {
        if s.ordered.insert(id).inserted { e.append(.unitOrdered(id: id)) }
    }

    private static func resolveAttack(_ p: AttackPreview, side: Side, _ s: inout GameState, _ e: inout [GameEvent]) {
        var faces: [Int] = []
        for _ in 0..<p.dice { faces.append(s.rng.rollDie()) }
        e.append(.diceRolled(attacker: p.attackerID, target: p.targetID, faces: faces))
        let hits = faces.filter(Dice.isHit).count
        let flags = faces.filter(Dice.isFlag).count

        if hits > 0, inflict(p.targetID, hits, by: side, &s, &e) { return }
        for _ in 0..<flags {
            guard let t = s.unit(p.targetID) else { return }
            let dir = t.side.retreatDirection
            let options = t.position.neighbors().filter {
                s.map.contains($0) && s.unit(at: $0) == nil && ($0.xPos - t.position.xPos) * dir > 0
            }
            if let dest = options.max(by: {
                s.map.terrain(at: $0).rules.defenseReduction < s.map.terrain(at: $1).rules.defenseReduction
            }) {
                if let i = s.units.firstIndex(where: { $0.id == t.id }) { s.units[i].position = dest }
                e.append(.unitRetreated(id: t.id, from: t.position, to: dest))
            } else {
                e.append(.retreatBlocked(id: t.id))
                if inflict(t.id, 1, by: side, &s, &e) { return }
            }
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
