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
        // The top player's left flank is the bottom player's right flank.
        XCTAssertTrue(Sector.left.contains(col: 11, mapWidth: 12, for: .german))
        XCTAssertFalse(Sector.left.contains(col: 0, mapWidth: 12, for: .german))
        XCTAssertTrue(Sector.left.contains(col: 0, mapWidth: 12, for: .british))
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

    func testTrenchProtectsAgainstRangedFire() throws {
        var rows = Array(repeating: "............", count: 11)
        rows[2] = ".....t......"
        var s = newGame([inf(.british, 2, 2), inf(.german, 5, 2)], rows: rows)
        try GameEngine.apply(.playCard(s.hand(.british)[0].id), to: &s)
        let p = try XCTUnwrap(GameEngine.attackOptions(for: 1, in: s).first)
        XCTAssertFalse(p.isClose)
        XCTAssertEqual(p.range, 3)
        XCTAssertEqual(p.dice, 1)
        XCTAssertEqual(p.ignoreSoldiers, 2)
        XCTAssertEqual(p.ignoreFlags, 2)
        // With 2 soldiers ignored and 1 die, only a Burst can hit: 1/6.
        XCTAssertEqual(p.expectedHits, 1.0 / 6.0, accuracy: 1e-9)
        XCTAssertEqual(p.retreatChance, 0, accuracy: 1e-9)
    }

    func testCloseCombatUsesThreeDiceAndDeadlyHits() throws {
        var s = newGame([inf(.british, 2, 2), inf(.german, 3, 2)])
        try GameEngine.apply(.playCard(s.hand(.british)[0].id), to: &s)
        let p = try XCTUnwrap(GameEngine.attackOptions(for: 1, in: s).first)
        XCTAssertTrue(p.isClose)
        XCTAssertEqual(p.dice, 3)
        // Close combat hits on Soldier x2, Burst, Deadly = 4/6 per die.
        XCTAssertEqual(p.expectedHits, 2.0, accuracy: 1e-9)
    }

    func testAdjacentUnitMustCloseCombat() throws {
        var s = newGame([inf(.british, 2, 2), inf(.german, 3, 2), inf(.german, 5, 2)])
        try GameEngine.apply(.playCard(s.hand(.british)[0].id), to: &s)
        let opts = GameEngine.attackOptions(for: 1, in: s)
        XCTAssertEqual(opts.map(\.targetID), [2])
        XCTAssertThrowsError(try GameEngine.apply(.attack(unitID: 1, targetID: 3), to: &s)) {
            XCTAssertEqual($0 as? RuleError, .mustCloseCombat)
        }
    }

    func testForestEntryCostsADie() throws {
        var rows = Array(repeating: "............", count: 11)
        rows[2] = "...f........"
        var s = newGame([inf(.british, 2, 2), inf(.german, 5, 2)], rows: rows)
        try GameEngine.apply(.playCard(s.hand(.british)[0].id), to: &s)
        try GameEngine.apply(.move(unitID: 1, to: HexCoord(3, 2)), to: &s)
        let p = try XCTUnwrap(GameEngine.attackOptions(for: 1, in: s).first)
        XCTAssertEqual(p.baseDice, 2)          // range 2
        XCTAssertEqual(p.attackerPenalty, 1)
        XCTAssertEqual(p.dice, 1)
    }

    func testOddsMatchBruteForce() {
        for n in 1...3 {
            for close in [false, true] {
                var eh = 0.0, total = 0.0
                var rolls = Array(repeating: 1, count: n)
                outer: while true {
                    eh += Double(Dice.score(rolls.map(DieFace.init(roll:)), close: close, ignoreSoldiers: 1, ignoreFlags: 0).hits)
                    total += 1
                    var i = 0
                    while i < n && rolls[i] == 6 { rolls[i] = 1; i += 1 }
                    if i == n { break outer }
                    rolls[i] += 1
                }
                let o = Dice.odds(dice: n, close: close, ignoreSoldiers: 1, ignoreFlags: 0, strength: 4)
                XCTAssertEqual(o.0, eh / total, accuracy: 1e-9)
            }
        }
    }

    func testCustomDeckLoadsAndKeepsDefinitionIDs() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("deck-\(UUID().uuidString).json")
        let json = #"[{"id":"my_card","name":"Mine","text":"t","sectors":["left"],"count":2,"copies":3}]"#
        try json.data(using: .utf8)!.write(to: url)
        let defs = try CardLibrary.load(from: url)
        let deck = CardLibrary.makeDeck(from: defs)
        XCTAssertEqual(deck.count, 3)
        XCTAssertEqual(Set(deck.map(\.definitionID)), ["my_card"])
        let s = GameEngine.newGame(scenario: Scenarios.demo, seed: 3, cards: defs)
        XCTAssertEqual(s.hand(.british).count, 3)   // only 3 cards exist
    }

    func testRetreatIsTowardsOwnBaseline() throws {
        var checked = 0
        for seed in UInt64(1)...300 {
            // British fire on a German unit in mid-board; Germans retreat towards row 0.
            var s = newGame([inf(.british, 5, 8), inf(.german, 5, 6)], seed: seed)
            try GameEngine.apply(.playCard(s.hand(.british)[0].id), to: &s)
            let ev = try GameEngine.apply(.attack(unitID: 1, targetID: 2), to: &s)
            for e in ev {
                if case .unitRetreated(_, let from, let to) = e {
                    XCTAssertEqual(to.row, from.row - 1)
                    checked += 1
                }
            }
        }
        XCTAssertGreaterThan(checked, 0)
    }

    func testNoMovementAfterBattleBegins() throws {
        var s = newGame([inf(.british, 2, 2), inf(.german, 3, 2), inf(.british, 6, 6), inf(.german, 11, 10)])
        try GameEngine.apply(.playCard(s.hand(.british)[0].id), to: &s)
        try GameEngine.apply(.attack(unitID: 1, targetID: 2), to: &s)
        XCTAssertTrue(GameEngine.legalMoves(for: 3, in: s).isEmpty)
        XCTAssertThrowsError(try GameEngine.apply(.move(unitID: 3, to: HexCoord(6, 5)), to: &s)) {
            XCTAssertEqual($0 as? RuleError, .battleStarted)
        }
    }

    func testPerSectorCardOrdersOneUnitInEachSector() throws {
        let rif = [CardDefinition(id: "rif", name: "RiF", text: "", sectors: [.left, .centre, .right],
                                  count: 1, copies: 6, perSector: true)]
        var s = GameEngine.newGame(scenario: miniScenario([
            inf(.british, 0, 9), inf(.british, 1, 9),      // left only
            inf(.british, 5, 9), inf(.british, 10, 9),     // centre only, right only
            inf(.german, 6, 0)]), seed: 1, cards: rif)
        try GameEngine.apply(.playCard(s.hand(.british)[0].id), to: &s)
        try GameEngine.apply(.move(unitID: 1, to: HexCoord(0, 8)), to: &s)
        XCTAssertThrowsError(try GameEngine.apply(.move(unitID: 2, to: HexCoord(1, 8)), to: &s)) {
            XCTAssertEqual($0 as? RuleError, .cannotOrder, "left already used")
        }
        try GameEngine.apply(.move(unitID: 3, to: HexCoord(5, 8)), to: &s)
        try GameEngine.apply(.move(unitID: 4, to: HexCoord(10, 8)), to: &s)
        XCTAssertEqual(s.ordered.count, 3)
    }

    func testBaseDeckHasFortySectionCards() {
        XCTAssertEqual(CardLibrary.makeDeck(from: CardLibrary.standard).count, 40)
    }

    func testDieFaceDistribution() {
        let faces = (1...6).map(DieFace.init(roll:))
        XCTAssertEqual(faces.filter { $0 == .soldier }.count, 2)
        for f in [DieFace.burst, .hq, .flag, .deadly] { XCTAssertEqual(faces.filter { $0 == f }.count, 1) }
    }

    func testHQTokensFromDice() throws {
        var gained = false
        for seed in UInt64(1)...60 {
            var s = newGame([inf(.british, 2, 2), inf(.german, 3, 2)], seed: seed)
            try GameEngine.apply(.playCard(s.hand(.british)[0].id), to: &s)
            let before = s.hqCount(.british)
            let ev = try GameEngine.apply(.attack(unitID: 1, targetID: 2), to: &s)
            guard case .diceRolled(_, _, let rolls)? = ev.first(where: { if case .diceRolled = $0 { return true }; return false })
            else { return XCTFail("no roll") }
            let hqFaces = rolls.filter { DieFace(roll: $0) == .hq }.count
            XCTAssertEqual(s.hqCount(.british) - before, hqFaces)
            if hqFaces > 0 { gained = true }
        }
        XCTAssertTrue(gained)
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
        XCTAssertEqual(s.hqCount(.german), 2)
        XCTAssertFalse(CardLibrary.standard.isEmpty, "card JSON must decode")
    }
}
