import Foundation

public struct TerrainRules: Sendable {
    public var moveCost: Int
    public var stopsMovement: Bool      // unit must end its move here
    public var defenseReduction: Int    // dice removed from attacks against a unit here
    public var blocksLOS: Bool          // blocks line of sight passing through (not ending in) it
}

public enum Terrain: String, Codable, CaseIterable, Sendable {
    case open, trench, communicationTrench, wire, crater, woods, hills, building, ruins, bunker, road

    public var displayName: String {
        switch self {
        case .open: return "Open ground"
        case .trench: return "Trench"
        case .communicationTrench: return "Communication trench"
        case .wire: return "Barbed wire"
        case .crater: return "Shell crater"
        case .woods: return "Woods"
        case .hills: return "Hill"
        case .building: return "Building"
        case .ruins: return "Ruins"
        case .bunker: return "Bunker"
        case .road: return "Road"
        }
    }

    /// Placeholder values for the original demo rules; see RULES_IMPLEMENTATION.md.
    public var rules: TerrainRules {
        switch self {
        case .open: return TerrainRules(moveCost: 1, stopsMovement: false, defenseReduction: 0, blocksLOS: false)
        case .trench, .communicationTrench: return TerrainRules(moveCost: 1, stopsMovement: false, defenseReduction: 1, blocksLOS: false)
        case .wire: return TerrainRules(moveCost: 1, stopsMovement: true, defenseReduction: 0, blocksLOS: false)
        case .crater: return TerrainRules(moveCost: 1, stopsMovement: false, defenseReduction: 1, blocksLOS: false)
        case .woods: return TerrainRules(moveCost: 1, stopsMovement: true, defenseReduction: 1, blocksLOS: true)
        case .hills: return TerrainRules(moveCost: 1, stopsMovement: false, defenseReduction: 1, blocksLOS: true)
        case .building: return TerrainRules(moveCost: 1, stopsMovement: true, defenseReduction: 2, blocksLOS: true)
        case .ruins: return TerrainRules(moveCost: 1, stopsMovement: true, defenseReduction: 1, blocksLOS: false)
        case .bunker: return TerrainRules(moveCost: 1, stopsMovement: true, defenseReduction: 2, blocksLOS: false)
        case .road: return TerrainRules(moveCost: 1, stopsMovement: false, defenseReduction: 0, blocksLOS: false)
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
