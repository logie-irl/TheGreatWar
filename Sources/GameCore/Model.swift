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
    public let diceByRange: [Int]   // index 0 = range 1
}

public extension UnitKind {
    var def: UnitTypeDef {
        switch self {
        case .infantry:
            return UnitTypeDef(name: "Infantry", maxStrength: 4, moveAllowance: 2, range: 3, diceByRange: [3, 2, 1])
        }
    }
}

public struct Unit: Codable, Identifiable, Sendable {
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
    public var text: String
    public var sectors: [Sector]
    public var count: Int
}

public enum CardLibrary {
    /// Original placeholder cards. Replace by loading authorised data later.
    static let json = #"""
    [
     {"id":"probe_left","name":"Probe Left","text":"Order up to 3 units in the left sector.","sectors":["left"],"count":3,"copies":2},
     {"id":"probe_centre","name":"Probe Centre","text":"Order up to 3 units in the centre sector.","sectors":["centre"],"count":3,"copies":2},
     {"id":"probe_right","name":"Probe Right","text":"Order up to 3 units in the right sector.","sectors":["right"],"count":3,"copies":2},
     {"id":"general_advance","name":"General Advance","text":"Order up to 2 units in any sector.","sectors":["left","centre","right"],"count":2,"copies":3},
     {"id":"push_left","name":"Flank Push Left","text":"Order up to 4 units in the left sector.","sectors":["left"],"count":4,"copies":1},
     {"id":"push_centre","name":"Concentrated Push","text":"Order up to 4 units in the centre sector.","sectors":["centre"],"count":4,"copies":1},
     {"id":"push_right","name":"Flank Push Right","text":"Order up to 4 units in the right sector.","sectors":["right"],"count":4,"copies":1}
    ]
    """#

    public static var standard: [CardDefinition] {
        guard let data = json.data(using: .utf8),
              let defs = try? JSONDecoder().decode([CardDefinition].self, from: data) else { return [] }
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
        case .diceRolled(let a, let t, let f): return "Unit #\(a) fires on #\(t): \(f.map(String.init).joined(separator: " "))"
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
    case alreadyAttacked, movedTooFar, alreadyMoved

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
        }
    }
}
