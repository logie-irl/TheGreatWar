import XCTest
@testable import GameCore

final class HexTests: XCTestCase {
    func testDistanceAndNeighbours() {
        let a = HexCoord(3, 4)
        XCTAssertEqual(a.neighbors().count, 6)
        for n in a.neighbors() { XCTAssertEqual(a.distance(to: n), 1) }
        XCTAssertEqual(HexCoord(0, 0).distance(to: HexCoord(3, 0)), 3)
        XCTAssertEqual(HexCoord(0, 0).distance(to: HexCoord(0, 2)), 2)
    }

    func testLineEndpointsAndLength() {
        let a = HexCoord(1, 1), b = HexCoord(6, 5)
        let l = a.line(to: b)
        XCTAssertEqual(l.first, a)
        XCTAssertEqual(l.last, b)
        XCTAssertEqual(l.count, a.distance(to: b) + 1)
        for (p, q) in zip(l, l.dropFirst()) { XCTAssertEqual(p.distance(to: q), 1) }
    }

    func testSectorOverlap() {
        // 12 wide: left 0-4, centre 3-8, right 7-11
        XCTAssertTrue(Sector.left.contains(col: 4, mapWidth: 12))
        XCTAssertTrue(Sector.centre.contains(col: 4, mapWidth: 12))
        XCTAssertFalse(Sector.right.contains(col: 4, mapWidth: 12))
        XCTAssertTrue(Sector.right.contains(col: 7, mapWidth: 12))
        XCTAssertTrue(Sector.centre.contains(col: 7, mapWidth: 12))
    }
}

final class RNGTests: XCTestCase {
    func testDeterministic() {
        var a = SeededRNG(seed: 42), b = SeededRNG(seed: 42)
        for _ in 0..<100 { XCTAssertEqual(a.rollDie(), b.rollDie()) }
    }

    func testDieRange() {
        var r = SeededRNG(seed: 7)
        var seen = Set<Int>()
        for _ in 0..<600 { let f = r.rollDie(); XCTAssert((1...6).contains(f)); seen.insert(f) }
        XCTAssertEqual(seen.count, 6)
    }
}

/// Builds a tiny open-ground scenario for precise rules tests.
func miniScenario(_ units: [UnitPlacement], rows: [String]? = nil) -> ScenarioDefinition {
    ScenarioDefinition(name: "Test", introduction: "", objectives: [], width: 12, height: 11,
                       rows: rows ?? Array(repeating: "............", count: 11),
                       units: units, handSize: 4, medalsToWin: 2, firstSide: .british)
}

let allSectorsCard = [CardDefinition(id: "all", name: "All", text: "", sectors: [.left, .centre, .right], count: 3, copies: 8)]

final class EngineTests: XCTestCase {

    func newGame(_ u: [UnitPlacement], rows: [String]? = nil, seed: UInt64 = 1) -> GameState {
        GameEngine.newGame(scenario: miniScenario(u, rows: rows), seed: seed, cards: allSectorsCard)
    }

    func inf(_ side: Side, _ c: Int, _ r: Int, _ s: Int? = nil) -> UnitPlacement {
        UnitPlacement(side: side, kind: .infantry, col: c, row: r, strength: s)
    }

    func testMustPlayCardFirst() {
        var s = newGame([inf(.british, 2, 2), inf(.german, 8, 2)])
        XCTAssertThrowsError(try GameEngine.apply(.move(unitID: 1, to: HexCoord(3, 2)), to: &s)) {
            XCTAssertEqual($0 as? RuleError, .mustPlayCard)
        }
        XCTAssertThrowsError(try GameEngine.apply(.endTurn, to: &s))
    }

    func testMoveRangeAndOccupancy() throws {
        var s = newGame([inf(.british, 2, 2), inf(.british, 3, 2), inf(.german, 9, 2)])
        try GameEngine.apply(.playCard(s.hand(.british)[0].id), to: &s)
        let moves = GameEngine.legalMoves(for: 1, in: s)
        XCTAssertNil(moves[HexCoord(3, 2)], "occupied hex")
        XCTAssertEqual(moves[HexCoord(1, 2)], 1)
        XCTAssertEqual(moves[HexCoord(0, 2)], 2)
        XCTAssertNil(moves[HexCoord(5, 2)], "beyond allowance")
        XCTAssertThrowsError(try GameEngine.apply(.move(unitID: 1, to: HexCoord(5, 2)), to: &s))
        try GameEngine.apply(.move(unitID: 1, to: HexCoord(0, 2)), to: &s)
        XCTAssertEqual(s.unit(1)?.position, HexCoord(0, 2))
        XCTAssertThrowsError(try GameEngine.apply(.move(unitID: 1, to: HexCoord(1, 2)), to: &s))
    }

    func testWoodsStopMovement() throws {
        var rows = Array(repeating: "............", count: 11)
        rows[2] = "...f........"
        var s = newGame([inf(.british, 2, 2), inf(.german, 10, 8)], rows: rows)
        try GameEngine.apply(.playCard(s.hand(.british)[0].id), to: &s)
        let moves = GameEngine.legalMoves(for: 1, in: s)
        XCTAssertEqual(moves[HexCoord(3, 2)], 1)
        XCTAssertNil(moves[HexCoord(4, 2)], "cannot move through woods")
    }

    func testCannotAttackAfterMovingTwo() throws {
        var s = newGame([inf(.british, 2, 2), inf(.german, 6, 2)])
        try GameEngine.apply(.playCard(s.hand(.british)[0].id), to: &s)
        try GameEngine.apply(.move(unitID: 1, to: HexCoord(4, 2)), to: &s)
        XCTAssertThrowsError(try GameEngine.apply(.attack(unitID: 1, targetID: 2), to: &s)) {
            XCTAssertEqual($0 as? RuleError, .movedTooFar)
        }
    }

    func testOrderLimit() throws {
        var s = newGame([inf(.british, 0, 0), inf(.british, 0, 2), inf(.british, 0, 4), inf(.british, 0, 6),
                         inf(.german, 11, 10)])
        try GameEngine.apply(.playCard(s.hand(.british)[0].id), to: &s)   // count 3
        try GameEngine.apply(.move(unitID: 1, to: HexCoord(1, 0)), to: &s)
        try GameEngine.apply(.move(unitID: 2, to: HexCoord(1, 2)), to: &s)
        try GameEngine.apply(.move(unitID: 3, to: HexCoord(1, 4)), to: &s)
        XCTAssertThrowsError(try GameEngine.apply(.move(unitID: 4, to: HexCoord(1, 6)), to: &s)) {
            XCTAssertEqual($0 as? RuleError, .cannotOrder)
        }
    }

    func testLineOfSightBlockedByUnit() throws {
        var s = newGame([inf(.british, 2, 2), inf(.british, 3, 2), inf(.german, 4, 2)])
        try GameEngine.apply(.playCard(s.hand(.british)[0].id), to: &s)
        XCTAssertFalse(GameEngine.lineOfSight(from: HexCoord(2, 2), to: HexCoord(4, 2), in: s))
        XCTAssertTrue(GameEngine.attackOptions(for: 1, in: s).isEmpty)
        XCTAssertEqual(GameEngine.attackOptions(for: 2, in: s).count, 1)
    }

    func testTerrainReducesDice() throws {
        var rows = Array(repeating: "............", count: 11)
        rows[2] = "...t........"
        var s = newGame([inf(.british, 2, 2), inf(.german, 3, 2)], rows: rows)
        try GameEngine.apply(.playCard(s.hand(.british)[0].id), to: &s)
        let p = try XCTUnwrap(GameEngine.attackOptions(for: 1, in: s).first)
        XCTAssertEqual(p.baseDice, 3)
        XCTAssertEqual(p.terrainReduction, 1)
        XCTAssertEqual(p.dice, 2)
    }

    func testCombatIsDeterministicAndConsistent() throws {
        func run(seed: UInt64) throws -> GameState {
            var s = newGame([inf(.british, 2, 2), inf(.german, 3, 2)], seed: seed)
            try GameEngine.apply(.playCard(s.hand(.british)[0].id), to: &s)
            try GameEngine.apply(.attack(unitID: 1, targetID: 2), to: &s)
            return s
        }
        for seed in UInt64(1)...30 {
            let a = try run(seed: seed), b = try run(seed: seed)
            XCTAssertEqual(a.log, b.log)
            XCTAssertEqual(a.unit(2)?.strength, b.unit(2)?.strength)
            XCTAssertEqual(a.unit(2)?.position, b.unit(2)?.position)
            if let t = a.unit(2) { XCTAssert(t.strength >= 1 && t.strength <= 4) }
        }
    }

    func testDestroyAwardsMedalAndWins() throws {
        // Find a seed where three dice remove a 1-strength target.
        var won = false
        for seed in UInt64(1)...200 {
            var s = newGame([inf(.british, 2, 2), inf(.german, 3, 2, 1), inf(.german, 9, 9)], seed: seed)
            s.rules.medalsToWin = 1
            try GameEngine.apply(.playCard(s.hand(.british)[0].id), to: &s)
            let ev = try GameEngine.apply(.attack(unitID: 1, targetID: 2), to: &s)
            if ev.contains(where: { if case .unitDestroyed = $0 { return true }; return false }) {
                XCTAssertNil(s.unit(2))
                XCTAssertEqual(s.medalCount(.british), 1)
                XCTAssertEqual(s.winner, .british)
                XCTAssertThrowsError(try GameEngine.apply(.endTurn, to: &s))
                won = true
                break
            }
        }
        XCTAssertTrue(won)
    }

    func testEndTurnRefillsHandAndSwitchesSide() throws {
        var s = newGame([inf(.british, 2, 2), inf(.german, 9, 2)])
        try GameEngine.apply(.playCard(s.hand(.british)[0].id), to: &s)
        XCTAssertEqual(s.hand(.british).count, 3)
        try GameEngine.apply(.endTurn, to: &s)
        XCTAssertEqual(s.hand(.british).count, 4)
        XCTAssertEqual(s.activeSide, .german)
        XCTAssertEqual(s.phase, .playCard)
        XCTAssertEqual(s.discards[.british]?.count, 1)
        try GameEngine.apply(.playCard(s.hand(.german)[0].id), to: &s)
        try GameEngine.apply(.endTurn, to: &s)
        XCTAssertEqual(s.turn, 2)
    }

    func testSaveRoundTripAndReplay() throws {
        var s = GameEngine.newGame(scenario: Scenarios.demo, seed: 99)
        var steps = 0
        while s.winner == nil && steps < 400, let c = SimpleAI.nextCommand(in: s) {
            try GameEngine.apply(c, to: &s)
            steps += 1
        }
        let decoded = try SaveGame.decode(try SaveGame.encode(s))
        XCTAssertEqual(decoded.log, s.log)
        let replayed = try SaveGame.replay(scenario: Scenarios.demo, seed: 99, commands: s.history)
        XCTAssertEqual(replayed.log, s.log)
    }

    func testAIOnlyIssuesLegalCommandsAndGameProgresses() throws {
        for seed in UInt64(1)...5 {
            var s = GameEngine.newGame(scenario: Scenarios.demo, seed: seed)
            var steps = 0
            while s.winner == nil && steps < 3000, let c = SimpleAI.nextCommand(in: s) {
                XCTAssertNoThrow(try GameEngine.apply(c, to: &s), "seed \(seed) step \(steps)")
                steps += 1
            }
            XCTAssertGreaterThan(s.turn, 1)
        }
    }

    func testDemoScenarioIsValid() {
        let d = Scenarios.demo
        XCTAssertEqual(d.rows.count, d.height)
        for r in d.rows { XCTAssertEqual(r.count, d.width) }
        let s = GameEngine.newGame(scenario: d, seed: 1)
        XCTAssertEqual(Set(s.units.map(\.position)).count, s.units.count, "no stacked units")
        for u in s.units { XCTAssertTrue(s.map.contains(u.position)) }
        XCTAssertEqual(s.hand(.british).count, 4)
        XCTAssertFalse(CardLibrary.standard.isEmpty, "card JSON must decode")
    }
}
