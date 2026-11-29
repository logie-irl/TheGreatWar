import Foundation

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
    public static let demo: ScenarioDefinition = {
        let british: [(Int, Int)] = [(0, 2), (1, 3), (1, 4), (0, 5), (1, 6), (0, 7), (1, 8), (2, 9)]
        let german: [(Int, Int)] = [(11, 2), (10, 3), (10, 4), (11, 5), (10, 6), (11, 7), (10, 8), (9, 9)]
        return ScenarioDefinition(
            name: "Ridge 104 (Demonstration)",
            introduction: "Spring 1917. A British brigade must break a German salient across shell-torn ground. An original scenario for testing the engine.",
            objectives: ["First side to earn 5 Victory Medals wins.", "A medal is earned for each enemy unit destroyed."],
            width: 12, height: 11,
            rows: [
                "..ff.=...hh.",
                ".f...=..b.h.",
                "tt...=.o..tt",
                ".....=.wwo..",
                "....o=ww....",
                "tt..r=.w.btt",
                ".....=ww.o..",
                "tt...=..w.kk",
                ".f...=..r.f.",
                ".ff..=...hh.",
                "..f..=.....h"
            ],
            units: british.map { UnitPlacement(side: .british, kind: .infantry, col: $0.0, row: $0.1, strength: nil) }
                 + german.map { UnitPlacement(side: .german, kind: .infantry, col: $0.0, row: $0.1, strength: nil) },
            handSize: 4, medalsToWin: 5, firstSide: .british, startingHQ: 2)
    }()
}
