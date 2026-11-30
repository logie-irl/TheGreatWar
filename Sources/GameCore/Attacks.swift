import Foundation

/// An attack that has been declared and is waiting on a reaction window before it rolls or resolves.
public struct AttackInProgress: Codable, Sendable, Equatable {
    public var attackerID: Int
    public var targetID: Int
    public var close: Bool
    public var modifiers: AttackModifiers
    public var attackerStart: HexCoord
    public var defenderStart: HexCoord
    public var isFury: Bool
    public var rolls: [Int]? = nil
    public var preview: AttackPreview? = nil
    public var cancelSoldierHits = false       // Body Armour
}

/// Attacks and reaction windows.
///
/// An attack runs in three steps, each of which can pause for the defender:
///   declare → [Surprise Ambush / Strike First] → roll → [Body Armour] → resolve → [Butt & Bayonet / Return Fire]
/// Counter-attacks made by reaction cards resolve at once and open no further windows.
extension GameEngine {

    // MARK: Attacks

    static func performAttack(_ uid: Int, _ tid: Int, card: CombatCard?, _ s: inout GameState, _ events: inout [GameEvent]) throws {
        let u = try actingUnit(uid, in: s)
        guard nothingPending(s) else { throw RuleError.reactionPending }
        guard !s.noBattle.contains(uid), s.orderPlan.mode != .rushAndRotation else { throw RuleError.cannotBattle }
        let isFury = s.battleFury.contains(uid)
        let again = barrageSecondAttack(u, in: s)
        guard isFury || again || !s.attacked.contains(uid) else { throw RuleError.alreadyAttacked }
        guard isFury || again || (s.moved[uid] ?? 0) <= moveAndFireLimit(u, in: s) else { throw RuleError.movedTooFar }
        guard let t = s.unit(tid), t.side != u.side else { throw RuleError.illegalTarget }
        let raid = s.trenchRaid?.unitID == uid
        let range = u.position.distance(to: t.position)
        guard range >= 1, range <= u.kind.def.range, !(isFury || raid) || range == 1 else { throw RuleError.illegalTarget }
        if again && !isFury && u.kind == .mortar && range == 1 { throw RuleError.illegalTarget }
        if range > 1 && !adjacentEnemies(of: u, in: s).isEmpty { throw RuleError.mustCloseCombat }
        var mods = AttackModifiers.forCard(card?.effect)
        if isFury { mods.extraCloseDice += 1; mods.notes.append("Battle Fury: +1 die.") }
        guard preview(attacker: u, target: t, in: s, modifiers: mods) != nil else { throw RuleError.noLineOfSight }
        order(uid, &s, &events)
        s.attacked.insert(uid)
        s.attackCount[uid, default: 0] += 1
        if isFury {
            s.battleFury.remove(uid)
            s.furyAttacks[uid, default: 0] += 1
        }
        s.attackInProgress = AttackInProgress(attackerID: uid, targetID: tid, close: range == 1, modifiers: mods,
                                              attackerStart: u.position, defenderStart: t.position, isFury: isFury)
        // Surprise Ambush / Strike First: after the close combat is declared, before the roll.
        if range == 1, offerReaction(.closeCombatDeclared, attacker: u, defender: t, &s, &events) { return }
        rollAttack(&s, &events)
    }

    /// Roll the declared attack (unless the attacker was wiped out or forced back meanwhile).
    static func rollAttack(_ s: inout GameState, _ e: inout [GameEvent]) {
        guard var atk = s.attackInProgress else { return }
        guard s.winner == nil, let a = s.unit(atk.attackerID), a.position == atk.attackerStart,
              let t = s.unit(atk.targetID),
              let p = preview(attacker: a, target: t, in: s, modifiers: atk.modifiers) else {
            s.attackInProgress = nil
            if s.winner == nil { e.append(.attackCancelled(id: atk.attackerID)) }
            return
        }
        var rolls: [Int] = []
        for _ in 0..<p.dice { rolls.append(s.rng.rollDie()) }
        e.append(.diceRolled(attacker: a.id, target: t.id, faces: rolls))
        atk.rolls = rolls
        atk.preview = p
        s.attackInProgress = atk
        // Body Armour: after a ranged roll that scores Soldier hits, before the results.
        let soldierHits = max(0, rolls.filter { DieFace(roll: $0) == .soldier }.count - p.ignoreSoldiers)
        if !p.isClose, soldierHits > 0, t.kind.isSoldierUnit,
           offerReaction(.rangedRolled, attacker: a, defender: t, &s, &e) { return }
        finishAttack(&s, &e)
    }

    /// Apply the rolled attack, then offer Gaining Ground and the after-combat reactions.
    static func finishAttack(_ s: inout GameState, _ e: inout [GameEvent]) {
        guard let atk = s.attackInProgress, let rolls = atk.rolls, let p = atk.preview else {
            s.attackInProgress = nil
            return
        }
        s.attackInProgress = nil
        let uid = atk.attackerID
        let side = s.unit(uid)?.side ?? s.activeSide
        let faces = rolls.map(DieFace.init(roll:))
        var o = Dice.score(faces, close: p.deadlyHits, ignoreSoldiers: p.ignoreSoldiers, ignoreFlags: p.ignoreFlags)
        if atk.cancelSoldierHits {
            o.hits -= max(0, faces.filter { $0 == .soldier }.count - p.ignoreSoldiers)
            e.append(.soldierHitsCancelled(id: atk.targetID))
        }
        applyOutcome(o, faces: faces, p, attackerKind: s.unit(uid)?.kind, side: side, &s, &e)
        guard s.winner == nil else { return }
        // Gaining Ground: after a close combat that empties the defender's hex, the attacker may advance.
        let raid = s.trenchRaid?.unitID == uid
        if p.isClose, let a = s.unit(uid), a.kind.def.canGainGround, s.unit(at: p.target) == nil,
           raid || !((s.moved[uid] ?? 0) > 0 && s.map.rules(at: a.position).stopsMovement) {
            let continues = atk.isFury && (s.furyAttacks[uid] ?? 0) < 2
            s.pendingAdvance = PendingAdvance(unitID: uid, to: p.target, battleFury: !atk.isFury, furyContinues: continues)
            e.append(.advanceOffered(id: uid, to: p.target))
        }
        // Butt & Bayonet / Return Fire: the defender held its ground.
        if let d = s.unit(atk.targetID), d.position == atk.defenderStart, let a = s.unit(uid) {
            offerReaction(p.isClose ? .closeCombatResolved : .rangedResolved, attacker: a, defender: d, &s, &e)
        }
    }

    static func applyOutcome(_ o: Dice.Outcome, faces: [DieFace], _ p: AttackPreview, attackerKind: UnitKind?, side: Side,
                             _ s: inout GameState, _ e: inout [GameEvent]) {
        // A mortar Burst also blows away wire in the target hex.
        if attackerKind == .mortar, s.map.wire.contains(p.target), faces.contains(.burst) {
            s.map.wire.remove(p.target)
            e.append(.wireRemoved(hex: p.target))
        }
        if o.hq > 0 && !(side == s.activeSide && s.orderPlan.noHQFromRolls) {
            s.hq[side, default: 0] += o.hq
            e.append(.hqGained(side: side, amount: o.hq))
        }
        if o.hits > 0, inflict(p.targetID, o.hits, by: side, &s, &e) { return }
        applyRetreats(p.targetID, flags: o.flags, by: side, &s, &e)
    }

    /// Roll and resolve an attack at once (counter-attacks from reaction cards).
    static func resolveAttack(_ p: AttackPreview, side: Side, _ s: inout GameState, _ e: inout [GameEvent]) {
        var rolls: [Int] = []
        for _ in 0..<p.dice { rolls.append(s.rng.rollDie()) }
        e.append(.diceRolled(attacker: p.attackerID, target: p.targetID, faces: rolls))
        let faces = rolls.map(DieFace.init(roll:))
        let o = Dice.score(faces, close: p.deadlyHits, ignoreSoldiers: p.ignoreSoldiers, ignoreFlags: p.ignoreFlags)
        applyOutcome(o, faces: faces, p, attackerKind: s.unit(p.attackerID)?.kind, side: side, &s, &e)
    }

    static func counter(_ d: BattleUnit, _ a: BattleUnit, _ m: AttackModifiers, _ s: inout GameState, _ e: inout [GameEvent]) {
        guard s.winner == nil, let p = preview(attacker: d, target: a, in: s, modifiers: m) else { return }
        resolveAttack(p, side: d.side, &s, &e)
    }

    // MARK: Reaction windows

    /// Cards the reacting side could play in this window right now.
    public static func reactionOptions(_ w: PendingReaction.Window, side: Side, attacker: BattleUnit?, defender: BattleUnit?,
                                       in s: GameState) -> [String] {
        var out: [String] = []
        let hq = s.hqCount(side)
        func combat(_ effect: CombatEffect, _ ok: Bool) {
            guard ok, !s.combatPlayedOnEnemyTurn,
                  let c = s.combatHand(side).first(where: { $0.effect == effect && $0.hqCost <= hq }) else { return }
            out.append(c.id)
        }
        switch w {
        case .commandPlayed:
            combat(.holdAtAllCosts, true)
            let c = s.orderPlan.card
            combat(.lostMessenger, c?.family == .probe || c?.family == .attack || c?.effect == .infantryAssault)
        case .closeCombatDeclared:
            guard let a = attacker, let d = defender else { break }
            let canStrike = preview(attacker: d, target: a, in: s) != nil
            combat(.surpriseAmbush, canStrike && d.kind.isSoldierUnit)
            if canStrike, let sf = s.hand(side).first(where: { $0.effect == .strikeFirst }) { out.append(sf.id) }
        case .unitMoved:
            combat(.trenchFoot, attacker?.kind.isSoldierUnit ?? false)
        case .rangedRolled:
            combat(.bodyArmour, defender?.kind.isSoldierUnit ?? false)
        case .closeCombatResolved:
            guard let a = attacker, let d = defender else { break }
            combat(.buttAndBayonet, d.position.distance(to: a.position) == 1 && preview(attacker: d, target: a, in: s) != nil)
        case .rangedResolved:
            guard let a = attacker, let d = defender else { break }
            combat(.returnFire, adjacentEnemies(of: d, in: s).isEmpty && preview(attacker: d, target: a, in: s) != nil)
        case .artilleryDeclared:
            combat(.shellShortage, true)
        }
        return out
    }

    /// Open a reaction window for the non-active side if it holds a card that fits. Returns true if
    /// play now waits for their answer.
    @discardableResult
    static func offerReaction(_ w: PendingReaction.Window, attacker: BattleUnit?, defender: BattleUnit?,
                              fromHex: HexCoord? = nil, deferred: Command? = nil,
                              _ s: inout GameState, _ e: inout [GameEvent]) -> Bool {
        guard s.winner == nil else { return false }
        let side = s.activeSide.opponent
        let options = reactionOptions(w, side: side, attacker: attacker, defender: defender, in: s)
        guard !options.isEmpty else { return false }
        s.pendingReaction = PendingReaction(window: w, side: side, attackerID: attacker?.id, defenderID: defender?.id,
                                            options: options, deferred: deferred, fromHex: fromHex)
        e.append(.reactionOffered(side: side, defender: defender?.id ?? attacker?.id ?? 0))
        return true
    }

    static func react(_ cardID: String, _ s: inout GameState, _ e: inout [GameEvent]) throws {
        guard let r = s.pendingReaction, r.options.contains(cardID) else { throw RuleError.noReaction }
        let side = r.side
        var effect: CombatEffect? = nil
        if let cmd = s.hand(side).first(where: { $0.id == cardID }) {
            // Strike First is a Command card: it goes to the discard pile; its owner draws first at turn end.
            s.hands[side] = s.hand(side).filter { $0.id != cardID }
            s.commandDiscard.append(cmd)
            s.strikeFirstSide = side
            e.append(.commandCardReaction(side: side, card: cmd.name))
        } else {
            let card = try combatCardInHand(cardID, side: side, in: s)
            guard !s.combatPlayedOnEnemyTurn else { throw RuleError.combatCardAlreadyPlayed }
            guard s.hqCount(side) >= card.hqCost else { throw RuleError.notEnoughHQ }
            spendCombatCard(card, side: side, &s, &e)
            s.combatPlayedOnEnemyTurn = true
            effect = card.effect
        }
        s.pendingReaction = nil

        switch r.window {
        case .commandPlayed:
            var deferred = r.deferred
            if effect == .holdAtAllCosts {
                s.holdAtAllCosts = side
                e.append(.flagsIgnoredForTurn(side: side))
            }
            if effect == .lostMessenger {
                reduceOrdersToOne(&s)
                e.append(.ordersReduced(side: s.activeSide))
                // A Combat card committed with the Command card goes back to its owner's hand. It was
                // never paid for, so the refund is automatic; the play itself is used up.
                if let d = deferred, let cid = withCommandCardID(d),
                   let back = s.combatHand(s.activeSide).first(where: { $0.id == cid }) {
                    s.combatPlayedOnOwnTurn = true
                    e.append(.combatCardRefunded(side: s.activeSide, card: back.name))
                    deferred = nil
                }
            }
            if let d = deferred { replay(d, &s, &e) }

        case .closeCombatDeclared:
            if let d = s.unit(r.defenderID ?? -1), let a = s.unit(r.attackerID ?? -1) {
                let m = effect == .surpriseAmbush
                    ? AttackModifiers(extraDice: 1, notes: ["Surprise Ambush: battles first with +1 die."])
                    : AttackModifiers(notes: ["Strike First: battles first."])
                counter(d, a, m, &s, &e)
            }
            rollAttack(&s, &e)

        case .unitMoved:
            if let id = r.attackerID, let from = r.fromHex, let i = s.units.firstIndex(where: { $0.id == id }) {
                let at = s.units[i].position
                if s.unit(at: from) == nil { s.units[i].position = from }
                s.moved[id] = 99            // no further movement
                s.noBattle.insert(id)       // and no battle this turn
                e.append(.unitReturned(id: id, from: at, to: s.units[i].position))
            }

        case .rangedRolled:
            s.attackInProgress?.cancelSoldierHits = true
            finishAttack(&s, &e)

        case .closeCombatResolved, .rangedResolved:
            if let d = s.unit(r.defenderID ?? -1), let a = s.unit(r.attackerID ?? -1) {
                let m = r.window == .closeCombatResolved
                    ? AttackModifiers(extraDice: 1, notes: ["Butt & Bayonet: battle back with +1 die."])
                    : AttackModifiers(extraDice: 2, notes: ["Return Fire: +2 dice."])
                counter(d, a, m, &s, &e)
            }

        case .artilleryDeclared:
            s.shellShortage = true
            resumeArtillery(&s, &e)
        }
    }

    static func declineReaction(_ s: inout GameState, _ e: inout [GameEvent]) throws {
        guard let r = s.pendingReaction else { throw RuleError.noReaction }
        s.pendingReaction = nil
        switch r.window {
        case .commandPlayed: if let d = r.deferred { replay(d, &s, &e) }
        case .closeCombatDeclared: rollAttack(&s, &e)
        case .unitMoved: if let id = r.attackerID { afterMove(id, &s, &e) }
        case .rangedRolled: finishAttack(&s, &e)
        case .closeCombatResolved, .rangedResolved: break
        case .artilleryDeclared: resumeArtillery(&s, &e)
        }
    }

    /// Carry out a command that was waiting on a reaction window. If the reaction made it illegal
    /// (Lost Messenger leaves no order for it), it simply does not happen.
    static func replay(_ c: Command, _ s: inout GameState, _ e: inout [GameEvent]) {
        var t = s
        var ev = e
        do {
            try dispatch(c, &t, &ev)
            s = t
            e = ev
        } catch {
            s.log.append("The planned action can no longer be carried out.")
        }
    }

    static func withCommandCardID(_ c: Command) -> String? {
        switch c {
        case .playCombatCard(let id, _): return id
        case .playCombatCardWith(let id, _): return id
        default: return nil
        }
    }

    /// Lost Messenger: only 1 battlefield unit may be ordered, and no reserve artillery.
    static func reduceOrdersToOne(_ s: inout GameState) {
        var plan = s.orderPlan
        var kept = plan.allowances.filter { $0.fromCard && !$0.artilleryOnly }
        if kept.count > 1 { kept = [kept[0]] }
        plan.allowances = kept.map { a in
            var b = a
            b.count = 1
            b.battlefieldOnly = true
            b.label = "1 battlefield unit" + (a.sectors.map { " in " + $0.map(\.displayName).joined(separator: " & ") } ?? "")
            return b
        }
        plan.artilleryAttacks = 0
        plan.summary = plan.allowances.map(\.label).joined(separator: " + ")
        s.orderPlan = plan
    }

    // MARK: Combat card bookkeeping

    static func combatCardInHand(_ id: String, side: Side, in s: GameState) throws -> CombatCard {
        guard let c = s.combatHand(side).first(where: { $0.id == id }) else { throw RuleError.notInHand }
        return c
    }

    /// The active side's one combat card for the turn is still free (or this is the card Counter
    /// Intelligence allows them to play as well).
    public static func ownSlotOpen(_ card: CombatCard, in s: GameState) -> Bool {
        !s.combatPlayedOnOwnTurn || card.id == s.bonusCombatCardID
    }

    static func markOwnPlay(_ card: CombatCard, _ s: inout GameState) {
        if card.id == s.bonusCombatCardID {
            s.bonusCombatCardID = nil
        } else {
            s.combatPlayedOnOwnTurn = true
        }
    }

    /// Pay a card's HQ and move it from hand to the shared discard pile.
    static func spendCombatCard(_ card: CombatCard, side: Side, cost: Int? = nil, _ s: inout GameState, _ e: inout [GameEvent]) {
        s.hq[side, default: 0] -= cost ?? card.hqCost
        s.combatHands[side] = s.combatHand(side).filter { $0.id != card.id }
        s.combatDiscard.append(card)
        e.append(.combatCardPlayed(side: side, card: card.name))
    }
}
