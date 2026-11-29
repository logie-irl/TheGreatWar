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
    /// Direction (in x) a retreating unit of this side moves.
    public var retreatDirection: Double { self == .british ? -1 : 1 }
}

public enum UnitKind: String, Codable, Sendable {
    case infantry
}

public struct UnitTypeDef: Sendable {
    public let name: String
    public let maxStrength: Int
    public let moveAllowance: Int
    public let range: Int
    public let diceByRange: [Int]   // index 0 = range 1 (close combat)
    public var moveAndFire: Int { 1 } // max hexes moved and still allowed to battle
}

public extension UnitKind {
    var def: UnitTypeDef {
        switch self {
        case .infantry:
            return UnitTypeDef(name: "Infantry", maxStrength: 4, moveAllowance: 2, range: 4, diceByRange: [3, 2, 1, 1])
        }
    }
}

public struct BattleUnit: Codable, Identifiable, Sendable {
    public let id: Int
    public let side: Side
    public let kind: UnitKind
    public var position: HexCoord
    public var strength: Int

    public var name: String { "\(side == .british ? "Br" : "Ge") \(kind.def.name) #\(id)" }
}

// MARK: - Cards

public struct CardDefinition: Codable, Sendable {
    public var id: String
    public var name: String
    public var text: String
    public var sectors: [Sector]
    public var count: Int
    public var copies: Int
}

public struct CommandCard: Codable, Identifiable, Sendable {
    public var id: String          // unique instance id, e.g. "probe_left#1"
    public var name: String
    /// The card definition id this copy came from (used to look up card art).
    public var definitionID: String { String(id.split(separator: "#").first ?? Substring(id)) }
    public var text: String
    public var sectors: [Sector]
    public var count: Int
}

public enum CardLibrary {
    /// Original placeholder cards. Replace by loading authorised data later.
    /// Original placeholder cards modelled on the published section-card structure (1, 2, 3 or all units).
    static let json = #"""
    [
     {"id":"scout_left","name":"Scout the Left","text":"Order 1 unit in the left sector.","sectors":["left"],"count":1,"copies":2},
     {"id":"raid_left","name":"Trench Raid Left","text":"Order 2 units in the left sector.","sectors":["left"],"count":2,"copies":3},
     {"id":"advance_left","name":"Advance Left","text":"Order 3 units in the left sector.","sectors":["left"],"count":3,"copies":2},
     {"id":"over_top_left","name":"Over the Top Left","text":"Order every unit in the left sector.","sectors":["left"],"count":99,"copies":1},
     {"id":"scout_centre","name":"Scout the Centre","text":"Order 1 unit in the centre sector.","sectors":["centre"],"count":1,"copies":2},
     {"id":"raid_centre","name":"Trench Raid Centre","text":"Order 2 units in the centre sector.","sectors":["centre"],"count":2,"copies":3},
     {"id":"advance_centre","name":"Advance Centre","text":"Order 3 units in the centre sector.","sectors":["centre"],"count":3,"copies":2},
     {"id":"over_top_centre","name":"Over the Top Centre","text":"Order every unit in the centre sector.","sectors":["centre"],"count":99,"copies":1},
     {"id":"scout_right","name":"Scout the Right","text":"Order 1 unit in the right sector.","sectors":["right"],"count":1,"copies":2},
     {"id":"raid_right","name":"Trench Raid Right","text":"Order 2 units in the right sector.","sectors":["right"],"count":2,"copies":3},
     {"id":"advance_right","name":"Advance Right","text":"Order 3 units in the right sector.","sectors":["right"],"count":3,"copies":2},
     {"id":"over_top_right","name":"Over the Top Right","text":"Order every unit in the right sector.","sectors":["right"],"count":99,"copies":1},
     {"id":"coordinated","name":"Coordinated Push","text":"Order up to 3 units in any sectors.","sectors":["left","centre","right"],"count":3,"copies":2}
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
                CommandCard(id: "\(d.id)#\(n)", name: d.name, text: d.text, sectors: d.sectors, count: d.count)
            }
        }
    }
}

// MARK: - Commands, events, errors

public enum Command: Codable, Sendable {
    case playCard(String)
    case move(unitID: Int, to: HexCoord)
    case attack(unitID: Int, targetID: Int)
    case endTurn
}

public enum GameEvent: Codable, Sendable {
    case cardPlayed(side: Side, card: String)
    case unitOrdered(id: Int)
    case unitMoved(id: Int, from: HexCoord, to: HexCoord)
    case diceRolled(attacker: Int, target: Int, faces: [Int])
    case hqGained(side: Side, amount: Int)
    case unitHit(id: Int, hits: Int, remaining: Int)
    case unitRetreated(id: Int, from: HexCoord, to: HexCoord)
    case retreatBlocked(id: Int)
    case unitDestroyed(id: Int, by: Side)
    case turnEnded(side: Side)
    case gameWon(side: Side)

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
        case .turnEnded(let s): return "\(s.displayName) ends their turn."
        case .gameWon(let s): return "\(s.displayName) win the battle!"
        }
    }
}

public enum RuleError: Error, LocalizedError, Equatable {
    case gameOver, cardAlreadyPlayed, mustPlayCard, cardNotInHand
    case notYourUnit, cannotOrder, illegalMove, illegalTarget, noLineOfSight
    case alreadyAttacked, movedTooFar, alreadyMoved, mustCloseCombat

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
        }
    }
}
