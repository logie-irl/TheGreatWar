import Foundation

/// A hex that awards a Victory Medal while (temporary) or once (permanent) occupied.
public struct ObjectiveHex: Codable, Sendable, Equatable {
    public var name: String
    public var col: Int
    public var row: Int
    public var side: Side?        // nil = either side may claim it
    public var permanent: Bool
    public var coord: HexCoord { HexCoord(col, row) }
}

public struct UnitPlacement: Codable, Sendable {
    public var side: Side
    public var kind: UnitKind
    public var col: Int
    public var row: Int
    public var strength: Int?
}

/// A scenario as stored on disk (JSON). Original content only.
public struct ScenarioDefinition: Codable, Sendable {
    public var name: String
    public var introduction: String
    public var objectives: [String]
    public var width: Int
    public var height: Int
    /// One string per row; each character is a terrain code from `legend`.
    public var rows: [String]
    public var units: [UnitPlacement]
    public var handSize: Int
    public var medalsToWin: Int
    public var firstSide: Side
    public var startingHQ: Int? = nil
    public var objectiveHexes: [ObjectiveHex]? = nil
    public var startingCombatCards: Int? = nil   // default 2 each

    public static let legend: [Character: Terrain] = [
        ".": .open, "t": .trench, "c": .communicationTrench, "w": .wire, "o": .crater,
        "f": .woods, "h": .hills, "b": .building, "r": .ruins, "k": .bunker, "=": .road
    ]

    public func makeMap() -> BattleMap {
        var cells: [Terrain] = []
        for r in 0..<height {
            let chars = r < rows.count ? Array(rows[r]) : []
            for c in 0..<width {
                cells.append(c < chars.count ? (Self.legend[chars[c]] ?? .open) : .open)
            }
        }
        return BattleMap(width: width, height: height, cells: cells)
    }
}

public enum Scenarios {
    /// "Ridge 104" — an original demonstration scenario (fictional location).
    /// Germans hold the top edge (row 0), British the bottom edge.
    public static let demo: ScenarioDefinition = {
        let german: [(Int, Int, UnitKind)] = [(0, 1, .infantry), (2, 1, .infantry), (3, 1, .machineGun), (6, 1, .infantry),
                                              (7, 1, .infantry), (9, 1, .infantry), (10, 1, .infantry), (11, 1, .infantry),
                                              (6, 0, .mortar)]
        let british: [(Int, Int, UnitKind)] = [(0, 9, .infantry), (2, 9, .infantry), (4, 9, .infantry), (5, 9, .infantry),
                                               (6, 9, .infantry), (9, 9, .machineGun), (10, 9, .infantry), (11, 9, .infantry),
                                               (5, 10, .mortar)]
        return ScenarioDefinition(
            name: "Ridge 104 (Demonstration)",
            introduction: "Spring 1917. A British brigade must cross shell-torn ground to break a German trench line. An original scenario for testing the engine.",
            objectives: ["First side to earn 5 Victory Medals wins.",
                         "1 medal for each enemy unit destroyed.",
                         "1 temporary medal for each objective hex you occupy (the Ruins and two shell craters in no-man's land); lost if you leave it."],
            width: 12, height: 11,
            rows: [
                "..f..hh..b..",
                "tttt..tt.ttt",
                ".o..w..o.w..",
                "..ww.oo.ww..",
                ".o...r...o.f",
                "f..o..oo..o.",
                "..o..r..o...",
                "..ww.o..ww.o",
                ".w..o..w..o.",
                "ttt.ttt..ttt",
                "..b..ff..h.."
            ],
            units: british.map { UnitPlacement(side: .british, kind: $0.2, col: $0.0, row: $0.1, strength: nil) }
                 + german.map { UnitPlacement(side: .german, kind: $0.2, col: $0.0, row: $0.1, strength: nil) },
            handSize: 4, medalsToWin: 5, firstSide: .british, startingHQ: 2,
            objectiveHexes: [
                ObjectiveHex(name: "West Crater", col: 1, row: 4, side: nil, permanent: false),
                ObjectiveHex(name: "The Ruins", col: 5, row: 4, side: nil, permanent: false),
                ObjectiveHex(name: "East Crater", col: 10, row: 5, side: nil, permanent: false)
            ])
    }()
}
