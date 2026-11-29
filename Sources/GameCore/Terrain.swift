import Foundation

public struct TerrainRules: Sendable, Equatable {
    public var stopsMovement: Bool          // entering ends the unit's move
    public var attackerPenalty: Int         // dice lost by a unit that entered this hex this turn
    public var ignoreSoldiersRanged: Int    // soldier symbols the defender ignores vs ranged fire
    public var ignoreSoldiersClose: Int     // ... vs close combat
    public var ignoreFlagsRanged: Int
    public var ignoreFlagsClose: Int
    public var blocksLOS: Bool              // blocks LOS when it lies between firer and target
    public var standard: Bool               // false = custom terrain not in the base game
    public var moveCost: Int { 1 }
}

public enum Terrain: String, Codable, CaseIterable, Sendable {
    case open, trench, communicationTrench, wire, crater, woods, hills, building, ruins, bunker, road

    public var displayName: String {
        switch self {
        case .open: return "Countryside"
        case .trench: return "Trench"
        case .communicationTrench: return "Communication trench"
        case .wire: return "Barbed wire"
        case .crater: return "Shell crater"
        case .woods: return "Forest"
        case .hills: return "Hill"
        case .building: return "Buildings"
        case .ruins: return "Building rubble"
        case .bunker: return "Bunker (custom)"
        case .road: return "Road (custom)"
        }
    }

    /// Values follow the published terrain summary as researched on 2026-11-29.
    /// See RULES_IMPLEMENTATION.md for sources and open questions.
    public var rules: TerrainRules {
        func r(_ stop: Bool, _ pen: Int, _ sr: Int, _ sc: Int, _ fr: Int, _ fc: Int, _ los: Bool, std: Bool = true) -> TerrainRules {
            TerrainRules(stopsMovement: stop, attackerPenalty: pen, ignoreSoldiersRanged: sr, ignoreSoldiersClose: sc,
                         ignoreFlagsRanged: fr, ignoreFlagsClose: fc, blocksLOS: los, standard: std)
        }
        switch self {
        case .open:                return r(false, 0, 0, 0, 0, 0, false)
        case .trench:              return r(false, 0, 2, 1, 2, 1, false)
        case .communicationTrench: return r(false, 0, 2, 1, 2, 1, false, std: false)   // ⚠ treated as trench
        case .wire:                return r(true, 1, 0, 0, 0, 0, false)
        case .crater:              return r(false, 0, 1, 1, 1, 1, false)
        case .woods:               return r(true, 1, 1, 1, 0, 0, true)
        case .hills:               return r(false, 0, 1, 1, 0, 0, false)   // ⚠ elevation LOS not modelled
        case .building:            return r(true, 1, 1, 1, 1, 1, true)
        case .ruins:               return r(true, 0, 1, 1, 1, 1, true)
        case .bunker:              return r(true, 0, 2, 2, 2, 2, false, std: false)
        case .road:                return r(false, 0, 0, 0, 0, 0, false, std: false)
        }
    }
}

public struct BattleMap: Codable, Sendable {
    public let width: Int
    public let height: Int
    public var cells: [Terrain]

    public init(width: Int, height: Int, cells: [Terrain]) {
        self.width = width
        self.height = height
        self.cells = cells
    }

    public func contains(_ c: HexCoord) -> Bool {
        c.col >= 0 && c.col < width && c.row >= 0 && c.row < height
    }

    public func terrain(at c: HexCoord) -> Terrain {
        guard contains(c) else { return .open }
        return cells[c.row * width + c.col]
    }

    public var allCoords: [HexCoord] {
        (0..<height).flatMap { r in (0..<width).map { HexCoord($0, r) } }
    }
}
