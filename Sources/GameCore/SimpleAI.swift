import Foundation

/// Heuristic AI. Sees only public state plus its own hand, and acts only via legal Commands.
///
/// Per eligible unit it compares: firing in place, moving within move-and-fire range then firing,
/// or a full move to advance. Each option is scored by expected damage, kill chance, advance
/// and the change in expected incoming fire ("exposure"). Tuned against a Python mirror of the
/// engine (Tools/sim): beats the greedy baseline AI ~71% of games on the demo scenario.
public enum SimpleAI {
    public struct Weights: Sendable {
        public var risk = 0.35       // penalty per expected incoming hit
        public var push = 0.25       // reward per hex closer to the nearest enemy
        public var minAttack = 0.15  // ignore attacks worth less than this
        public var minMove = 0.2     // ignore moves worth less than this
        public init() {}
    }

    public static func nextCommand(in s: GameState, weights w: Weights = Weights()) -> Command? {
        guard s.winner == nil else { return nil }
        let me = s.activeSide
        let enemies = s.units.filter { $0.side != me }
        guard !enemies.isEmpty else { return .endTurn }

        if let pa = s.pendingAdvance, let u = s.unit(pa.unitID), u.side == me {
            return shouldAdvance(pa, unit: u, in: s) ? .advance(unitID: u.id) : .holdGround
        }

        if s.phase == .playCard {
            let hand = s.hand(me)
            guard let best = hand.max(by: { cardScore($0, s, me, enemies) < cardScore($1, s, me, enemies) }) else { return nil }
            return .playCard(best.id)
        }

        // All movement precedes all battle, so moves are chosen first; attacks are
        // only issued once no worthwhile move remains.
        var best: (value: Double, command: Command)?
        var bestMove: (value: Double, command: Command)?
        func consider(_ v: Double, _ c: Command) {
            if case .move = c {
                if bestMove == nil || v > bestMove!.value { bestMove = (v, c) }
            } else if best == nil || v > best!.value { best = (v, c) }
        }

        for u in s.units where u.side == me && GameEngine.canAct(u, in: s)
            && (!s.attacked.contains(u.id) || s.battleFury.contains(u.id)) {
            let baseExposure = exposure(of: u, at: u.position, in: s)
            let (fireHere, target) = bestAttack(for: u, at: u.position, movedCost: nil, in: s)
            if let target, fireHere > w.minAttack {
                consider(fireHere, .attack(unitID: u.id, targetID: target))
            }
            guard s.moved[u.id] == nil else { continue }

            let nearest = enemies.map { $0.position.distance(to: u.position) }.min() ?? 0
            for (hex, cost) in GameEngine.legalMoves(for: u.id, in: s) {
                let exp = exposure(of: u, at: hex, in: s)
                let newNearest = enemies.map { $0.position.distance(to: hex) }.min() ?? 0
                let advance = Double(nearest - newNearest) * w.push
                var v: Double
                if cost <= u.kind.def.moveAndFire {
                    let (fireThere, _) = bestAttack(for: u, at: hex, movedCost: cost, in: s)
                    v = fireThere - fireHere + advance - w.risk * (exp - baseExposure)
                } else {
                    v = advance * 1.5 - w.risk * (exp - baseExposure) - (fireHere > w.minAttack ? fireHere : 0)
                }
                v += Double(s.map.terrain(at: hex).rules.ignoreSoldiersRanged) * 0.1
                v += objectiveValue(of: u, at: hex, in: s) - objectiveValue(of: u, at: u.position, in: s)
                if v > w.minMove { consider(v, .move(unitID: u.id, to: hex)) }
            }
        }
        return bestMove?.command ?? best?.command ?? .endTurn
    }

    /// Advance when it earns a Battle Fury attack on an adjacent enemy, or the new hex is at least as safe.
    static func shouldAdvance(_ pa: PendingAdvance, unit u: BattleUnit, in s: GameState) -> Bool {
        if pa.battleFury && s.units.contains(where: { $0.side != u.side && $0.position.distance(to: pa.to) == 1 }) {
            return true
        }
        if s.objectives.contains(where: { $0.coord == pa.to }) { return true }
        let coverTo = s.map.terrain(at: pa.to).rules.ignoreSoldiersRanged
        let coverHere = s.map.terrain(at: u.position).rules.ignoreSoldiersRanged
        return coverTo >= coverHere && exposure(of: u, at: pa.to, in: s) <= exposure(of: u, at: u.position, in: s) + 0.3
    }

    /// Reward for standing on (or approaching) objective hexes; denying the enemy counts too.
    static func objectiveValue(of u: BattleUnit, at hex: HexCoord, in s: GameState) -> Double {
        var v = 0.0
        for o in s.objectives {
            let mine = o.side == nil || o.side == u.side
            if hex == o.coord {
                v += mine ? 1.5 : 0.6
            } else if mine {
                v -= 0.05 * Double(hex.distance(to: o.coord))
            }
        }
        return v
    }

    static func attackValue(_ p: AttackPreview) -> Double {
        p.expectedHits + p.retreatChance * 0.3 + p.eliminationChance * 2.0
    }

    /// Best attack value for `u` if it stood at `hex` (hypothetical; does not mutate the real state).
    static func bestAttack(for u: BattleUnit, at hex: HexCoord, movedCost: Int?, in s: GameState) -> (Double, Int?) {
        var h = s
        if let i = h.units.firstIndex(where: { $0.id == u.id }) { h.units[i].position = hex }
        if let c = movedCost { h.moved[u.id] = c }
        let best = GameEngine.attackOptions(for: u.id, in: h).max { attackValue($0) < attackValue($1) }
        return (best.map(attackValue) ?? 0, best?.targetID)
    }

    /// Expected hits enemies could inflict on `u` at `hex` next turn (assumes they may step 1 closer; ignores LOS).
    static func exposure(of u: BattleUnit, at hex: HexCoord, in s: GameState) -> Double {
        let t = s.map.terrain(at: hex).rules
        var total = 0.0
        for e in s.units where e.side != u.side {
            let def = e.kind.def
            let d = e.position.distance(to: hex)
            guard d >= 1, d <= def.range + 1 else { continue }
            let r = max(1, d - 1)
            let close = r == 1
            total += Dice.odds(dice: def.diceByRange[r - 1], close: close,
                               ignoreSoldiers: close ? t.ignoreSoldiersClose : t.ignoreSoldiersRanged,
                               ignoreFlags: 0, strength: 99).0
        }
        return total
    }

    static func cardScore(_ c: CommandCard, _ s: GameState, _ me: Side, _ enemies: [BattleUnit]) -> Double {
        let mine = s.units.filter { u in
            u.side == me && c.sectors.contains { $0.contains(col: u.position.col, mapWidth: s.map.width, for: me) }
        }
        let engaged = mine.filter { u in enemies.contains { $0.position.distance(to: u.position) <= 4 } }
        return Double(min(c.totalOrders, engaged.count)) * 1.0 + Double(min(c.totalOrders, mine.count)) * 0.3
    }
}
