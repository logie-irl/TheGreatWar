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
        if s.phase == .setup { return placeBomber(in: s) }
        let me = s.activeSide
        if !s.pendingReconDraw.isEmpty { return reconChoice(in: s) }
        if s.pendingReaction != nil { return reaction(in: s) }
        let enemies = s.units.filter { $0.side != me }
        guard !enemies.isEmpty else { return endTurnCommand(in: s) }

        if let pa = s.pendingAdvance, let u = s.unit(pa.unitID), u.side == me {
            guard shouldAdvance(pa, unit: u, in: s) else { return .holdGround }
            // Battle Fury: worth it when an enemy will be adjacent after the advance.
            if pa.battleFury, !s.combatPlayedOnOwnTurn,
               let fury = s.combatHand(me).first(where: { $0.effect == .battleFury && $0.hqCost <= s.hqCount(me) }),
               s.units.contains(where: { $0.side != me && $0.position.distance(to: pa.to) == 1 }) {
                return .advanceWithFury(unitID: u.id, cardID: fury.id)
            }
            return .advance(unitID: u.id)
        }

        if s.phase == .playCard {
            let hand = s.hand(me)
            guard let best = hand.max(by: { cardScore($0, s, me, enemies) < cardScore($1, s, me, enemies) }) else { return nil }
            return .playCard(best.id)
        }

        if GameEngine.canPlayWithCommand(in: s), let c = combatCardChoice(in: s, enemies: enemies) { return c }

        // Breakthrough: a unit on the enemy baseline leaves the battlefield for a medal.
        if let u = s.units.first(where: { $0.side == me && GameEngine.canExit($0.id, in: s) }) {
            return .exitBattlefield(unitID: u.id)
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
            && (!s.attacked.contains(u.id) || s.battleFury.contains(u.id) || GameEngine.barrageSecondAttack(u, in: s)) {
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
                v += Double(s.map.rules(at: hex).ignoreSoldiersRanged) * 0.1
                v += objectiveValue(of: u, at: hex, in: s) - objectiveValue(of: u, at: u.position, in: s)
                if v > w.minMove { consider(v, .move(unitID: u.id, to: hex)) }
            }
        }
        if let m = bestMove?.command { return m }
        // The reserve artillery always fires before any unit battles.
        if s.attacked.isEmpty, let a = artilleryChoice(in: s) { return a }
        if let b = best?.command { return withAttackCard(b, in: s) }
        // Nothing to shoot at: clear wire.
        for u in s.units where u.side == me {
            if GameEngine.canClearWire(u.id, in: s) { return .clearWire(unitID: u.id) }
            if let h = GameEngine.wireTargets(for: u.id, in: s).first { return .shellWire(unitID: u.id, hex: h) }
        }
        return endTurnCommand(in: s)
    }

    // MARK: Set-up, Recon and artillery

    /// Bombers go to the infantry nearest the enemy.
    static func placeBomber(in s: GameState) -> Command? {
        guard let p = s.pendingBombers.first else { return nil }
        let candidates = s.units.filter { $0.side == p.side && $0.kind == .infantry && !$0.bomber }
        let enemies = s.units.filter { $0.side != p.side }
        func nearest(_ u: BattleUnit) -> Int { enemies.map { $0.position.distance(to: u.position) }.min() ?? 99 }
        guard let u = candidates.min(by: { (nearest($0), $0.id) < (nearest($1), $1.id) }) else { return nil }
        return .placeBomber(unitID: u.id)
    }

    /// Recon: take the Time Pressure medal when allowed, otherwise keep the more useful card.
    static func reconChoice(in s: GameState) -> Command {
        let me = s.activeSide
        if s.scenarioRules.timePressureSide == me && s.medalCount(me) + 1 < s.rules.medalsToWin {
            return .takeTimePressureMedal
        }
        let enemies = s.units.filter { $0.side != me }
        let best = s.pendingReconDraw.max { cardScore($0, s, me, enemies) < cardScore($1, s, me, enemies) }
        return .keepCommandCard(best?.id ?? s.pendingReconDraw[0].id)
    }

    /// Fire the reserve artillery when the expected damage to the enemy is worth the HQ spent.
    /// Uses only public information (no peeking at dice).
    static func artilleryChoice(in s: GameState) -> Command? {
        let me = s.activeSide
        let maxDice = GameEngine.maxTargetingDice(for: me, in: s)
        let free = GameEngine.freeTargetingDice(for: me, in: s)
        // Keep 1 HQ back for a reaction card unless the battery gets a free die.
        let dice = min(maxDice, max(free, s.hqCount(me) + free - 1))
        guard dice >= 1 else { return nil }
        let pMatch = 1 - pow(5.0 / 6.0, Double(dice - 1))           // a die shares its number with another
        let onTargetDice = Double(dice) * pMatch
        let ringDice = Double(dice) / 6
        func hitChance(_ h: HexCoord, onTarget: Bool) -> Double {
            let protected = s.map.rules(at: h).ignoreSoldiersRanged > 0
            return (onTarget ? 2.0 / 6 : 1.0 / 6) + (protected ? 0 : 2.0 / 6)
        }
        var best: (Double, HexCoord)?
        for target in s.units.filter({ $0.side != me }).map(\.position) where GameEngine.canOrderArtillery(at: target, in: s) {
            var v = 0.0
            func score(_ h: HexCoord, _ d: Double, onTarget: Bool) {
                guard let u = s.unit(at: h) else { return }
                let hits = d * hitChance(h, onTarget: onTarget)
                let kill = u.strength <= 1 ? hits : hits / Double(u.strength)
                v += (u.side == me ? -1.3 : 1) * (hits + kill)
            }
            score(target, onTargetDice, onTarget: true)
            for h in GameEngine.templateHexes(around: target, firedBy: me) { score(h, ringDice, onTarget: false) }
            if best == nil || v > best!.0 { best = (v, target) }
        }
        guard let pick = best, pick.0 > 0.25 * Double(dice - free) + 0.3 else { return nil }
        return .artillery(target: pick.1, dice: dice)
    }

    // MARK: Combat cards

    /// Answer a pending Butt & Bayonet / Return Fire offer: react if the HQ can be spared.
    public static func reaction(in s: GameState) -> Command {
        guard let r = s.pendingReaction,
              let card = s.combatHand(r.side).first(where: { $0.id == r.cardID }),
              s.hqCount(r.side) >= card.hqCost,
              let d = s.unit(r.defenderID), let a = s.unit(r.attackerID),
              GameEngine.preview(attacker: d, target: a, in: s) != nil else { return .declineReaction }
        return .react(cardID: r.cardID)
    }

    /// End of turn: draw while the combat hand is thin, otherwise bank HQ (using Improved Logistics if held).
    static func endTurnCommand(in s: GameState) -> Command {
        let me = s.activeSide
        let hand = s.combatHand(me)
        let canDraw = hand.count < s.rules.combatHandLimit && !(s.combatDeck.isEmpty && s.combatDiscard.isEmpty)
        if canDraw && (hand.count < 2 || s.hqCount(me) >= 4) { return .endTurnChoosing(EndTurnChoice(takeHQ: false)) }
        if !s.combatPlayedOnOwnTurn, let l = hand.first(where: { $0.effect == .improvedLogistics }) {
            return .endTurnChoosing(EndTurnChoice(takeHQ: true, logisticsCardID: l.id))
        }
        return .endTurnChoosing(EndTurnChoice(takeHQ: true))
    }

    /// A "with your command card" play worth its HQ, if any.
    static func combatCardChoice(in s: GameState, enemies: [BattleUnit]) -> Command? {
        let me = s.activeSide
        let hq = s.hqCount(me)
        var best: (Double, Command)?
        func offer(_ v: Double, _ c: Command) { if v > 0.6, best == nil || v > best!.0 { best = (v, c) } }
        let mine = s.units.filter { $0.side == me }
        for card in s.combatHand(me) where card.timing == .withCommand && card.hqCost <= hq {
            let cost = Double(card.hqCost) * 0.35
            switch card.effect {
            case .machineGunBarrage, .mortarBarrage:
                let kind: UnitKind = card.effect == .machineGunBarrage ? .machineGun : .mortar
                let shooters = mine.filter { $0.kind == kind && GameEngine.canAct($0, in: s) && !GameEngine.attackOptions(for: $0.id, in: s).isEmpty }
                offer(Double(shooters.count) * 1.2 - cost, .playCombatCard(cardID: card.id, targetID: nil))
            case .threeOnAMatch:
                if let t = enemies.min(by: { $0.strength < $1.strength }) {
                    offer((t.strength == 1 ? 1.4 : 0.6) - cost, .playCombatCard(cardID: card.id, targetID: t.id))
                }
            case .physician:
                if let t = mine.max(by: { $0.kind.def.maxStrength - $0.strength < $1.kind.def.maxStrength - $1.strength }),
                   t.kind.def.maxStrength - t.strength >= 2, hq >= card.hqCost + 2 {
                    offer(Double(t.kind.def.maxStrength - t.strength) * 0.5, .playCombatCard(cardID: card.id, targetID: t.id))
                }
            case .stretcherBearer:
                // Remove a strong enemy sitting on an objective, or rescue a nearly-dead unit before it yields a medal.
                if let t = enemies.first(where: { e in s.objectives.contains { $0.hexes.contains(e.position) } }) {
                    offer(2.0 + Double(t.strength) * 0.2 - cost, .playCombatCard(cardID: card.id, targetID: t.id))
                }
            case .gasAttack:
                let ready = mine.filter { GameEngine.canAct($0, in: s) && $0.kind != .infantry }
                offer(Double(ready.count) * 0.4 - cost, .playCombatCard(cardID: card.id, targetID: nil))
            case .messengerPigeons:
                if let c = s.activeCard, c.sectors.count == 1, c.count < 99, !c.perSector {
                    offer(1.0 - cost, .playCombatCard(cardID: card.id, targetID: nil))
                }
            default: break
            }
        }
        return best?.1
    }

    /// Upgrade an attack with Hand Grenade (close) or Lice (target in cover) when affordable.
    static func withAttackCard(_ c: Command, in s: GameState) -> Command {
        guard case .attack(let uid, let tid) = c, !s.combatPlayedOnOwnTurn,
              let u = s.unit(uid), let t = s.unit(tid) else { return c }
        let me = s.activeSide
        let close = u.position.distance(to: t.position) == 1
        let flags = close ? s.map.rules(at: t.position).ignoreFlagsClose : s.map.rules(at: t.position).ignoreFlagsRanged
        for card in s.combatHand(me) where card.hqCost <= s.hqCount(me) {
            if card.effect == .handGrenade && close { return .attackWithCard(unitID: uid, targetID: tid, cardID: card.id) }
            if card.effect == .lice && flags > 0 { return .attackWithCard(unitID: uid, targetID: tid, cardID: card.id) }
        }
        return c
    }

    /// Advance when it earns a Battle Fury attack on an adjacent enemy, or the new hex is at least as safe.
    static func shouldAdvance(_ pa: PendingAdvance, unit u: BattleUnit, in s: GameState) -> Bool {
        if pa.battleFury && s.units.contains(where: { $0.side != u.side && $0.position.distance(to: pa.to) == 1 }) {
            return true
        }
        if s.objectives.contains(where: { $0.hexes.contains(pa.to) }) { return true }
        let coverTo = s.map.rules(at: pa.to).ignoreSoldiersRanged
        let coverHere = s.map.rules(at: u.position).ignoreSoldiersRanged
        return coverTo >= coverHere && exposure(of: u, at: pa.to, in: s) <= exposure(of: u, at: u.position, in: s) + 0.3
    }

    /// Reward for standing on (or approaching) objective hexes; denying the enemy counts too.
    static func objectiveValue(of u: BattleUnit, at hex: HexCoord, in s: GameState) -> Double {
        var v = 0.0
        for o in s.objectives {
            let mine = o.side == nil || o.side == u.side
            let worth = Double(o.value)
            if o.hexes.contains(hex) {
                v += (mine ? 1.5 : 0.6) * worth
            } else if mine, let d = o.hexes.map({ hex.distance(to: $0) }).min() {
                v -= 0.05 * worth * Double(d)
            }
        }
        // Breakthrough: every row nearer the enemy baseline is worth a little.
        if s.scenarioRules.breakthroughSide == u.side {
            let target = u.side.baselineAtTop ? s.map.height - 1 : 0
            v -= 0.04 * Double(abs(hex.row - target))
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
        let t = s.map.rules(at: hex)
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
            u.side == me && c.sectors.contains { $0.contains(u.position, mapWidth: s.map.width, for: me) }
        }
        let engaged = mine.filter { u in enemies.contains { $0.position.distance(to: u.position) <= 4 } }
        return Double(min(c.totalOrders, engaged.count)) * 1.0 + Double(min(c.totalOrders, mine.count)) * 0.3
    }
}
