import Foundation

/// Heuristic AI. Sees only public state plus its own hand, and acts only via legal Commands.
public enum SimpleAI {

    public static func nextCommand(in s: GameState) -> Command? {
        guard s.winner == nil else { return nil }
        let me = s.activeSide
        let enemies = s.units.filter { $0.side != me }

        if s.phase == .playCard {
            let hand = s.hand(me)
            guard !hand.isEmpty else { return nil }
            let best = hand.max { cardScore($0, s, me, enemies) < cardScore($1, s, me, enemies) }!
            return .playCard(best.id)
        }

        // 1. Best available attack (concentrate on weak targets).
        var bestAttack: (AttackPreview, Double)?
        for u in s.units where u.side == me {
            for p in GameEngine.attackOptions(for: u.id, in: s) {
                var v = p.expectedHits + p.retreatChance * 0.3
                if Double(p.targetStrength) <= p.expectedHits + 0.75 { v += 1.0 }  // medal opportunity
                if bestAttack == nil || v > bestAttack!.1 { bestAttack = (p, v) }
            }
        }
        if let best = bestAttack { return .attack(unitID: best.0.attackerID, targetID: best.0.targetID) }

        // 2. Advance towards the enemy, preferring defensive terrain.
        var bestMove: (Int, HexCoord, Double)?
        for u in s.units where u.side == me {
            let moves = GameEngine.legalMoves(for: u.id, in: s)
            guard !moves.isEmpty else { continue }
            let current = positionScore(u.position, s, enemies)
            for (hex, _) in moves {
                let gain = current - positionScore(hex, s, enemies)
                if gain > 0.25, bestMove == nil || gain > bestMove!.2 { bestMove = (u.id, hex, gain) }
            }
        }
        if let best = bestMove { return .move(unitID: best.0, to: best.1) }

        return .endTurn
    }

    /// Lower is better: distance to the nearest enemy (ideal: 2) minus cover.
    static func positionScore(_ h: HexCoord, _ s: GameState, _ enemies: [Unit]) -> Double {
        let d = enemies.map { $0.position.distance(to: h) }.min() ?? 0
        let distTerm = d >= 2 ? Double(d - 2) : 1.5
        return distTerm - Double(s.map.terrain(at: h).rules.defenseReduction) * 0.6
    }

    static func cardScore(_ c: CommandCard, _ s: GameState, _ me: Side, _ enemies: [Unit]) -> Double {
        let mine = s.units.filter { u in
            u.side == me && c.sectors.contains { $0.contains(col: u.position.col, mapWidth: s.map.width) }
        }
        let engaged = mine.filter { u in enemies.contains { $0.position.distance(to: u.position) <= 4 } }
        return Double(min(c.count, engaged.count)) * 1.0 + Double(min(c.count, mine.count)) * 0.3
    }
}
