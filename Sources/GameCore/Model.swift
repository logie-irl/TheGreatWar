import Foundation

// MARK: - Randomness (SplitMix64, fully deterministic and serialisable)

public struct SeededRNG: Codable, Sendable {
    public var state: UInt64
    public init(seed: UInt64) { state = seed }

    public mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }

    /// 1...6
    public mutating func rollDie() -> Int { Int(next() % 6) + 1 }

    public mutating func shuffle<T>(_ a: inout [T]) {
        guard a.count > 1 else { return }
        for i in stride(from: a.count - 1, to: 0, by: -1) {
            let j = Int(next() % UInt64(i + 1))
            a.swapAt(i, j)
        }
    }
}

// MARK: - Battle dice

/// One six-sided battle die: two Soldier faces, and one each of Burst, HQ, Flag and Deadly.
public enum DieFace: String, Codable, CaseIterable, Sendable {
    case soldier, burst, hq, flag, deadly

    /// Map a d6 roll (1...6) to a face.
    public init(roll: Int) {
        switch roll {
        case 1, 2: self = .soldier
        case 3: self = .burst
        case 4: self = .hq
        case 5: self = .flag
        default: self = .deadly
        }
    }

    public var symbol: String {
        switch self {
        case .soldier: return "Soldier"
        case .burst: return "Burst"
        case .hq: return "HQ"
        case .flag: return "Flag"
        case .deadly: return "Deadly"
        }
    }
}

// MARK: - Sides and units

public enum Side: String, Codable, CaseIterable, Sendable {
    case british, german
    public var opponent: Side { self == .british ? .german : .british }
    public var displayName: String { self == .british ? "British Army" : "Imperial German Army" }
    /// Armies face each other across the long edges: Germans at the top (row 0), British at the bottom.
    public var baselineAtTop: Bool { self == .german }
    /// Row step towards this side's own baseline (retreat direction).
    public var retreatRowStep: Int { baselineAtTop ? -1 : 1 }
}

public enum UnitKind: String, Codable, CaseIterable, Sendable {
    case infantry, machineGun, mortar
}

public struct UnitTypeDef: Sendable {
    public let name: String
    public let maxStrength: Int
    public let moveAllowance: Int
    public let moveAndFire: Int      // max hexes moved and still allowed to battle (0 = any move forbids battle)
    public let range: Int
    public let diceByRange: [Int]    // index 0 = range 1 (close combat)
    public let needsLOS: Bool
    public let canGainGround: Bool   // may advance after a successful close combat (and Battle Fury)
}

public extension UnitKind {
    /// Values from the base-game rulebook (see RULES_IMPLEMENTATION.md).
    var def: UnitTypeDef {
        switch self {
        case .infantry:
            return UnitTypeDef(name: "Infantry", maxStrength: 4, moveAllowance: 2, moveAndFire: 1,
                               range: 4, diceByRange: [3, 2, 1, 1], needsLOS: true, canGainGround: true)
        case .machineGun:
            // ⚠ strength 4 (weapon + 3 crew) assumed from the figure count.
            return UnitTypeDef(name: "Machine Gun", maxStrength: 4, moveAllowance: 1, moveAndFire: 0,
                               range: 5, diceByRange: [3, 3, 3, 1, 1], needsLOS: true, canGainGround: false)
        case .mortar:
            return UnitTypeDef(name: "Mortar", maxStrength: 4, moveAllowance: 1, moveAndFire: 0,
                               range: 6, diceByRange: [3, 2, 2, 2, 1, 1], needsLOS: false, canGainGround: false)
        }
    }
}

/// An offer to advance into a hex vacated by a successful close combat.
public struct PendingAdvance: Codable, Sendable, Equatable {
    public let unitID: Int
    public let to: HexCoord
    /// The unit may play a Battle Fury combat card with this advance for one bonus close combat
    /// (infantry only; a bonus close combat cannot earn another).
    public let battleFury: Bool
}

public struct BattleUnit: Codable, Identifiable, Sendable {
    public let id: Int
    public let side: Side
    public let kind: UnitKind
    public var position: HexCoord
    public var strength: Int
    /// Special Personnel Bomber attached (infantry only): +1 die in close combat, and Deadly
    /// sides also hit at range 2. The figure is not removed for losses; it falls with the unit.
    public var bomber: Bool = false

    public init(id: Int, side: Side, kind: UnitKind, position: HexCoord, strength: Int, bomber: Bool = false) {
        self.id = id
        self.side = side
        self.kind = kind
        self.position = position
        self.strength = strength
        self.bomber = bomber
    }

    enum CodingKeys: String, CodingKey { case id, side, kind, position, strength, bomber }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        side = try c.decode(Side.self, forKey: .side)
        kind = try c.decode(UnitKind.self, forKey: .kind)
        position = try c.decode(HexCoord.self, forKey: .position)
        strength = try c.decode(Int.self, forKey: .strength)
        bomber = try c.decodeIfPresent(Bool.self, forKey: .bomber) ?? false
    }

    public var name: String { "\(side == .british ? "Br" : "Ge") \(kind.def.name)\(bomber ? " + Bomber" : "") #\(id)" }
}

// MARK: - Cards

public struct CardDefinition: Codable, Sendable {
    public var id: String
    public var name: String
    public var text: String
    public var sectors: [Sector]
    public var count: Int
    public var copies: Int
    /// true: `count` units may be ordered in EACH listed sector (e.g. one per sector).
    public var perSector: Bool? = nil
}

public struct CommandCard: Codable, Identifiable, Sendable {
    public var id: String          // unique instance id, e.g. "probe_left#1"
    public var name: String
    /// The card definition id this copy came from (used to look up card art).
    public var definitionID: String { String(id.split(separator: "#").first ?? Substring(id)) }
    public var text: String
    public var sectors: [Sector]
    public var count: Int
    public var perSector: Bool = false

    /// Maximum units this card can order in total.
    public var totalOrders: Int { perSector ? count * sectors.count : count }
}

public enum CardLibrary {
    /// Base-game section cards (mechanics only; effect text is paraphrased). 40 cards.
    /// ⚠ Copies per card are not stated in the rules we could read: distribution assumed,
    /// verify against a physical deck (edit cards.json to correct). Tactic cards are not yet implemented.
    static let json = #"""
    [
     {"id":"recon_left","name":"Recon Left","text":"Order 1 unit in your left sector.","sectors":["left"],"count":1,"copies":2},
     {"id":"recon_centre","name":"Recon Centre","text":"Order 1 unit in your centre sector.","sectors":["centre"],"count":1,"copies":4},
     {"id":"recon_right","name":"Recon Right","text":"Order 1 unit in your right sector.","sectors":["right"],"count":1,"copies":2},
     {"id":"probe_left","name":"Probe Left","text":"Order 2 units in your left sector.","sectors":["left"],"count":2,"copies":4},
     {"id":"probe_centre","name":"Probe Centre","text":"Order 2 units in your centre sector.","sectors":["centre"],"count":2,"copies":5},
     {"id":"probe_right","name":"Probe Right","text":"Order 2 units in your right sector.","sectors":["right"],"count":2,"copies":4},
     {"id":"attack_left","name":"Attack Left","text":"Order 3 units in your left sector.","sectors":["left"],"count":3,"copies":3},
     {"id":"attack_centre","name":"Attack Centre","text":"Order 3 units in your centre sector.","sectors":["centre"],"count":3,"copies":4},
     {"id":"attack_right","name":"Attack Right","text":"Order 3 units in your right sector.","sectors":["right"],"count":3,"copies":3},
     {"id":"assault_left","name":"Assault Left","text":"Order every unit in your left sector.","sectors":["left"],"count":99,"copies":2},
     {"id":"assault_centre","name":"Assault Centre","text":"Order every unit in your centre sector.","sectors":["centre"],"count":99,"copies":1},
     {"id":"assault_right","name":"Assault Right","text":"Order every unit in your right sector.","sectors":["right"],"count":99,"copies":2},
     {"id":"recon_in_force","name":"Recon in Force","text":"Order 1 unit in each sector.","sectors":["left","centre","right"],"count":1,"copies":2,"perSector":true},
     {"id":"forward","name":"Forward","text":"Order 2 units in each sector.","sectors":["left","centre","right"],"count":2,"copies":1,"perSector":true},
     {"id":"out_flanked","name":"Out Flanked","text":"Order 2 units on each flank.","sectors":["left","right"],"count":2,"copies":1,"perSector":true}
    ]
    """#

    public static var standard: [CardDefinition] {
        guard let data = json.data(using: .utf8),
              let defs = try? JSONDecoder().decode([CardDefinition].self, from: data) else { return [] }
        return defs
    }

    /// Load a user-supplied deck (e.g. one matching the user's own physical cards).
    public static func load(from url: URL) throws -> [CardDefinition] {
        let defs = try JSONDecoder().decode([CardDefinition].self, from: Data(contentsOf: url))
        guard !defs.isEmpty else { throw CocoaError(.fileReadCorruptFile) }
        return defs
    }

    public static func makeDeck(from defs: [CardDefinition]) -> [CommandCard] {
        defs.flatMap { d in
            (1...max(1, d.copies)).map { n in
                CommandCard(id: "\(d.id)#\(n)", name: d.name, text: d.text, sectors: d.sectors, count: d.count,
                            perSector: d.perSector ?? false)
            }
        }
    }
}

// MARK: - Commands, events, errors

public enum Command: Codable, Sendable, Equatable {
    case playCard(String)
    case move(unitID: Int, to: HexCoord)
    case attack(unitID: Int, targetID: Int)
    case attackWithCard(unitID: Int, targetID: Int, cardID: String)   // Hand Grenade / Lice
    case playCombatCard(cardID: String, targetID: Int?)               // cards played with the command card
    case react(cardID: String)                                        // Butt & Bayonet / Return Fire
    case declineReaction
    case endTurnChoosing(EndTurnChoice)
    case artillery(target: HexCoord, dice: Int)                       // order the reserve artillery
    case clearWire(unitID: Int)                                       // infantry removes wire instead of battling
    case shellWire(unitID: Int, hex: HexCoord)                        // mortar fires on a wire hex
    case exitBattlefield(unitID: Int)                                 // breakthrough off the enemy baseline
    case advanceWithFury(unitID: Int, cardID: String)                 // gain ground and play Battle Fury
    case keepCommandCard(String)                                      // Recon: keep one of the two drawn
    case takeTimePressureMedal                                        // Recon under Time Pressure: medal instead
    case placeBomber(unitID: Int)                                     // scenario set-up
    case advance(unitID: Int)      // accept Gaining Ground
    case holdGround                // decline Gaining Ground
    case endTurn
}

public enum GameEvent: Codable, Sendable, Equatable {
    case cardPlayed(side: Side, card: String)
    case unitOrdered(id: Int)
    case unitMoved(id: Int, from: HexCoord, to: HexCoord)
    case diceRolled(attacker: Int, target: Int, faces: [Int])
    case hqGained(side: Side, amount: Int)
    case unitHit(id: Int, hits: Int, remaining: Int)
    case unitRetreated(id: Int, from: HexCoord, to: HexCoord)
    case retreatBlocked(id: Int)
    case advanceOffered(id: Int, to: HexCoord)
    case unitAdvanced(id: Int, from: HexCoord, to: HexCoord, battleFury: Bool)
    case unitDestroyed(id: Int, by: Side)
    case objectiveTaken(name: String, side: Side)
    case objectiveLost(name: String, side: Side)
    case turnEnded(side: Side)
    case gameWon(side: Side)
    case combatCardPlayed(side: Side, card: String)
    case combatCardDrawn(side: Side)
    case hqTaken(side: Side, amount: Int)
    case cardTurnedIn(side: Side)
    case combatCardRolled(card: String, target: Int, faces: [Int])
    case unitRecovered(id: Int, figures: Int)
    case unitRemoved(id: Int)
    case reactionOffered(side: Side, defender: Int)
    case artilleryFired(side: Side, target: HexCoord, targeting: [Int], onTarget: Int)
    case shellsLanded(hex: HexCoord, faces: [Int], onTarget: Bool)
    case craterCreated(hex: HexCoord)
    case wireRemoved(hex: HexCoord)
    case unitExited(id: Int, side: Side)
    case medalAwarded(side: Side, reason: String)
    case noMansLandShelled(side: Side, craters: [HexCoord])
    case bomberPlaced(id: Int)
    case reconDraw(side: Side)
    case firstPlayerRolled(british: Int, german: Int, first: Side)

    public var description: String {
        switch self {
        case .cardPlayed(let s, let c): return "\(s.displayName) plays \(c)."
        case .unitOrdered(let id): return "Unit #\(id) receives orders."
        case .unitMoved(let id, _, _): return "Unit #\(id) moves."
        case .diceRolled(let a, let t, let f): return "Unit #\(a) attacks #\(t): \(f.map { DieFace(roll: $0).symbol }.joined(separator: " "))"
        case .hqGained(let s, let n): return "\(s.displayName) gains \(n) HQ token(s)."
        case .unitHit(let id, let h, let r): return "Unit #\(id) takes \(h) hit(s), \(r) figures remain."
        case .unitRetreated(let id, _, _): return "Unit #\(id) retreats."
        case .retreatBlocked(let id): return "Unit #\(id) cannot retreat and takes a casualty."
        case .unitDestroyed(let id, let by): return "Unit #\(id) destroyed. Medal to \(by.displayName)."
        case .advanceOffered(let id, _): return "Unit #\(id) may gain ground."
        case .unitAdvanced(let id, _, _, let fury): return "Unit #\(id) gains ground\(fury ? " — Battle Fury!" : ".")"
        case .objectiveTaken(let n, let s): return "\(s.displayName) takes \(n) (+1 medal)."
        case .objectiveLost(let n, let s): return "\(s.displayName) loses \(n) (−1 medal)."
        case .combatCardPlayed(let s, let c): return "\(s.displayName) plays combat card: \(c)."
        case .combatCardDrawn(let s): return "\(s.displayName) draws a combat card."
        case .hqTaken(let s, let n): return "\(s.displayName) takes \(n) HQ."
        case .cardTurnedIn(let s): return "\(s.displayName) turns in a combat card for 1 HQ."
        case .combatCardRolled(let c, let t, let f): return "\(c) on #\(t): " + f.map { DieFace(roll: $0).symbol }.joined(separator: " ")
        case .unitRecovered(let id, let n): return "Unit #\(id) recovers \(n) figure(s)."
        case .unitRemoved(let id): return "Unit #\(id) is carried from the field."
        case .reactionOffered(let s, let d): return "\(s.displayName) may respond with unit #\(d)."
        case .artilleryFired(let s, let t, let dice, let on):
            return "\(s.displayName) reserve artillery fires on (\(t.col),\(t.row)): targeting dice \(dice.map(String.init).joined(separator: " "))\(on > 0 ? ", \(on) on target" : "")."
        case .shellsLanded(let h, let f, let on):
            return "Shells \(on ? "on target" : "land") at (\(h.col),\(h.row)): \(f.map { DieFace(roll: $0).symbol }.joined(separator: " "))"
        case .craterCreated(let h): return "A shell crater opens at (\(h.col),\(h.row))."
        case .wireRemoved(let h): return "Wire cleared at (\(h.col),\(h.row))."
        case .unitExited(let id, let s): return "Unit #\(id) breaks through off the enemy baseline (+1 medal to \(s.displayName))."
        case .medalAwarded(let s, let why): return "\(s.displayName) gains a medal: \(why)."
        case .noMansLandShelled(let s, let c): return "\(s.displayName) shells No-Man's-Land: \(c.count) crater(s)."
        case .bomberPlaced(let id): return "A Bomber joins unit #\(id)."
        case .reconDraw(let s): return "\(s.displayName) draws two command cards and keeps one (Recon)."
        case .firstPlayerRolled(let b, let g, let f): return "Roll for the first move: British \(b), German \(g). \(f.displayName) moves first."
        case .turnEnded(let s): return "\(s.displayName) ends their turn."
        case .gameWon(let s): return "\(s.displayName) win the battle!"
        }
    }
}

public enum RuleError: Error, LocalizedError, Equatable {
    case gameOver, cardAlreadyPlayed, mustPlayCard, cardNotInHand
    case notYourUnit, cannotOrder, illegalMove, illegalTarget, noLineOfSight
    case alreadyAttacked, movedTooFar, alreadyMoved, mustCloseCombat, battleStarted, noAdvance
    case notInHand, notEnoughHQ, wrongTiming, combatCardAlreadyPlayed, invalidTarget, reactionPending, noReaction, handFull
    case noArtillery, artilleryAlreadyFired, notInSection, noWire, notOnBaseline, choicePending, setupPending

    public var errorDescription: String? {
        switch self {
        case .gameOver: return "The battle is over."
        case .cardAlreadyPlayed: return "A Command Card has already been played this turn."
        case .mustPlayCard: return "Play a Command Card first."
        case .cardNotInHand: return "That card is not in your hand."
        case .notYourUnit: return "That is not one of your units."
        case .cannotOrder: return "That unit cannot be ordered by this card."
        case .illegalMove: return "That unit cannot move there."
        case .illegalTarget: return "That target is out of range."
        case .noLineOfSight: return "No line of sight to that target."
        case .alreadyAttacked: return "That unit has already attacked."
        case .movedTooFar: return "Units that move more than one hex cannot attack."
        case .alreadyMoved: return "That unit has already moved."
        case .mustCloseCombat: return "A unit adjacent to the enemy may only attack an adjacent unit."
        case .battleStarted: return "All movement must be finished before any battle begins."
        case .noAdvance: return "No unit may gain ground right now."
        case .notInHand: return "That combat card is not in your hand."
        case .notEnoughHQ: return "Not enough HQ tokens to play that card."
        case .wrongTiming: return "That card can't be played at this moment."
        case .combatCardAlreadyPlayed: return "Only one combat card may be played per turn (and one in reaction)."
        case .invalidTarget: return "That is not a valid target for this card."
        case .reactionPending: return "Waiting for the defender to respond."
        case .noReaction: return "There is nothing to respond to."
        case .handFull: return "Your combat card hand is full."
        case .noArtillery: return "The reserve artillery cannot be ordered with this card, or there is no HQ to spend."
        case .artilleryAlreadyFired: return "The reserve artillery has already fired this turn (it always fires first)."
        case .notInSection: return "That hex is not in a section this card orders."
        case .noWire: return "There is no wire there."
        case .notOnBaseline: return "Only a unit on the enemy baseline can break through."
        case .choicePending: return "Choose which command card to keep first."
        case .setupPending: return "Finish placing the Bombers first."
        }
    }
}
