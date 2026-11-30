import Foundation

/// Reserve artillery and No-Man's-Land shelling (rulebook pages 9 and 21-23).
extension GameEngine {

    /// Order the reserve artillery: spend HQ for targeting dice (up to the battery's strength; the
    /// Observation Advantage gives the first die free), roll them against the template around
    /// `target`, then roll battle dice on the On Target hex and each numbered hex.
    static func fireReserveArtillery(at target: HexCoord, dice requested: Int,
                                     _ s: inout GameState, _ e: inout [GameEvent]) throws {
        guard canOrderArtillery(at: target, in: s) else {
            throw s.artilleryFired ? RuleError.artilleryAlreadyFired
                : (s.activeCard.map(cardOrdersArtillery) == false ? RuleError.noArtillery
                   : (orderSlot(at: target, side: s.activeSide, in: s) == nil ? RuleError.notInSection : RuleError.noArtillery))
        }
        let side = s.activeSide
        let dice = min(requested, maxTargetingDice(for: side, in: s))
        guard dice >= 1 else { throw RuleError.noArtillery }
        let free = min(dice, freeTargetingDice(for: side, in: s))
        s.hq[side, default: 0] -= dice - free
        // The artillery's order counts against the card, in the target's section.
        if let slot = orderSlot(at: target, side: side, in: s) { s.orderSectors[artilleryOrderID] = slot }
        s.ordered.insert(artilleryOrderID)
        s.artilleryFired = true

        var targeting: [Int] = []
        for _ in 0..<dice { targeting.append(s.rng.rollDie()) }
        var counts = [Int](repeating: 0, count: 7)
        for t in targeting { counts[t] += 1 }
        // Dice that match another die are also On Target.
        let onTarget = (1...6).reduce(0) { $0 + (counts[$1] >= 2 ? counts[$1] : 0) }
        let devastating = counts.contains { $0 >= 3 }
        e.append(.artilleryFired(side: side, target: target, targeting: targeting, onTarget: onTarget))

        // Three or more matching: a direct hit. A shell crater appears (where the terrain allows) and
        // the On Target roll ignores all terrain protection.
        if devastating {
            let tile = s.map.terrain(at: target)
            if s.map.wire.contains(target) {
                s.map.wire.remove(target)
                s.map.craters.insert(target)
                e.append(.craterCreated(hex: target))
            } else if tile == .building || tile == .fortifiedBuilding {
                s.map.setTerrain(.ruins, at: target)
                e.append(.craterCreated(hex: target))
            } else if tile.takesShellCrater && !s.map.craters.contains(target) {
                s.map.craters.insert(target)
                e.append(.craterCreated(hex: target))
            }
        }

        if onTarget > 0 {
            shell(target, dice: onTarget, onTarget: true, ignoreTerrain: devastating, by: side, &s, &e)
        }
        let ring = templateHexes(around: target, firedBy: side)
        for n in 1...6 where counts[n] > 0 && s.winner == nil {
            shell(ring[n - 1], dice: counts[n], onTarget: false, ignoreTerrain: false, by: side, &s, &e)
        }
    }

    /// Battle dice landing on one hex. On Target: Burst and Deadly hit; around the template only Bursts.
    /// Soldiers hit after terrain protection. Bursts clear wire. Hits apply to any unit in the hex.
    private static func shell(_ hex: HexCoord, dice: Int, onTarget: Bool, ignoreTerrain: Bool, by side: Side,
                              _ s: inout GameState, _ e: inout [GameEvent]) {
        guard s.map.contains(hex), s.winner == nil else { return }
        let victim = s.unit(at: hex)
        guard victim != nil || s.map.wire.contains(hex) else { return }   // nothing there: no need to roll
        var rolls: [Int] = []
        for _ in 0..<dice { rolls.append(s.rng.rollDie()) }
        e.append(.shellsLanded(hex: hex, faces: rolls, onTarget: onTarget))
        let faces = rolls.map(DieFace.init(roll:))
        if s.map.wire.contains(hex) && faces.contains(.burst) {
            s.map.wire.remove(hex)
            e.append(.wireRemoved(hex: hex))
        }
        guard let v = victim else { return }
        let t = s.map.rules(at: hex)
        let ignoreS = ignoreTerrain ? 0 : t.ignoreSoldiersRanged
        let ignoreF = ignoreTerrain ? 0 : t.ignoreFlagsRanged
        let o = Dice.score(faces, close: onTarget, ignoreSoldiers: ignoreS, ignoreFlags: ignoreF)
        if o.hq > 0 {
            s.hq[side, default: 0] += o.hq
            e.append(.hqGained(side: side, amount: o.hq))
        }
        if o.hits > 0, inflict(v.id, o.hits, by: side, &s, &e) { return }
        applyRetreats(v.id, flags: o.flags, by: side, &s, &e)
    }

    /// No-Man's-Land shelling before the battle. Starting with the marked row nearest the enemy, roll a
    /// targeting die and count that many hexes from the left; place a crater; continue counting from the
    /// next hex until the count runs off the right edge. Then the next row toward the shelling player.
    static func shellNoMansLand(rows: [Int], by side: Side, _ s: inout GameState, _ e: inout [GameEvent]) {
        // The enemy sits at the top for the British, at the bottom for the Germans.
        let ordered = side.baselineAtTop ? rows.sorted(by: >) : rows.sorted()
        var made: [HexCoord] = []
        for r in ordered where r >= 0 && r < s.map.height {
            var pos = -1
            while true {
                pos += s.rng.rollDie()
                guard pos < s.map.rowLength(r) else { break }
                let h = HexCoord(pos, r)
                if s.unit(at: h) != nil { continue }
                let tile = s.map.terrain(at: h)
                if s.map.wire.contains(h) {
                    s.map.wire.remove(h)
                    s.map.craters.insert(h)
                    made.append(h)
                } else if tile == .open && !s.map.craters.contains(h) {
                    s.map.craters.insert(h)
                    made.append(h)
                }
            }
        }
        e.append(.noMansLandShelled(side: side, craters: made))
    }
}
