import XCTest
@testable import GameCore

/// French Army Expansion, the scenario book: church, bunker and stream terrain, medals counted
/// per unit, and the French tanks.
final class FrenchScenarioTests: XCTestCase {
    func inf(_ side: Side, _ c: Int, _ r: Int) -> UnitPlacement {
        UnitPlacement(side: side, kind: .infantry, col: c, row: r)
    }

    func game(_ sc: ScenarioDefinition) -> GameState {
        GameEngine.newGame(scenario: sc, seed: 1, cards: allSectorsCard, combatCards: [])
    }

    func play(_ s: inout GameState) throws {
        try GameEngine.apply(.playCard(s.hand(s.activeSide)[0].id), to: &s)
    }

    func testChurchAndBunkerProtection() {
        let church = Terrain.church.rules
        XCTAssertEqual(church.ignoreSoldiersRanged, 1)
        XCTAssertEqual(church.ignoreFlagsRanged, 2)
        XCTAssertTrue(church.stopsMovement && church.blocksLOS)
        let bunker = Terrain.bunker.rules
        XCTAssertEqual(bunker.ignoreSoldiersRanged, 2)
        XCTAssertEqual(bunker.ignoreSoldiersClose, 1)
        XCTAssertGreaterThan(bunker.ignoreFlagsClose, 10, "every Flag")
        XCTAssertTrue(bunker.blocksLOS)
        XCTAssertEqual(ScenarioDefinition.legend["C"], .church)
        XCTAssertEqual(ScenarioDefinition.legend["S"], .stream)
    }

    func testAUnitInAStreamMayBattleButNotInACanal() throws {
        var rows = Array(repeating: "............", count: 11)
        rows[6] = "SSSSSS~~~~~~"
        var s = game(miniScenario([inf(.british, 2, 6), inf(.british, 8, 6), inf(.german, 2, 4), inf(.german, 8, 4)], rows: rows))
        try play(&s)
        let inStream = try XCTUnwrap(s.unit(1)), inCanal = try XCTUnwrap(s.unit(2))
        let a = try XCTUnwrap(s.unit(3)), b = try XCTUnwrap(s.unit(4))
        XCTAssertNotNil(GameEngine.preview(attacker: inStream, target: a, in: s), "a stream does not stop a unit battling")
        XCTAssertNil(GameEngine.preview(attacker: inCanal, target: b, in: s), "a canal does")
        XCTAssertTrue(Terrain.stream.isImpassable(for: .tank))
        XCTAssertFalse(Terrain.stream.isImpassable(for: .infantry))
    }

    func testMedalsCountedPerUnitInATrenchLine() throws {
        var sc = miniScenario([inf(.british, 2, 2), inf(.british, 5, 2), inf(.british, 8, 8), inf(.german, 0, 0)])
        sc.medalsToWin = 9
        let line = (0..<12).map { HexCoord($0, 2) }
        sc.medalObjectives = [MedalObjective(name: "Trench", hexes: line, side: .british, kind: .perUnit, timing: .startOfTurn)]
        var s = game(sc)
        XCTAssertEqual(s.medalCount(.british), 2, "two units in the line at the start of the turn")
        XCTAssertEqual(s.objectiveMedals(.british), 2)
        // One of them leaves: its medal goes at once.
        try play(&s)
        try GameEngine.apply(.move(unitID: 1, to: HexCoord(2, 3)), to: &s)
        XCTAssertEqual(s.medalCount(.british), 1)
        // A third unit that arrives only counts from the start of the next French turn.
        if let i = s.units.firstIndex(where: { $0.id == 3 }) { s.units[i].position = HexCoord(9, 2) }
        var events: [GameEvent] = []
        GameEngine.updateObjectives(&s, &events)
        XCTAssertEqual(s.medalCount(.british), 1)
        GameEngine.startOfTurn(&s, &events)
        XCTAssertEqual(s.medalCount(.british), 2)
        XCTAssertEqual(s.objectiveMedals(.british), 2)
    }

    func testFrenchTanksUseStandInFigures() {
        XCTAssertEqual(TankModel.schneider.spec.tokens, TankModel.markIVMale.spec.tokens)
        XCTAssertTrue(TankModel.saintChamond.spec.male)
        XCTAssertFalse(TankModel.schneider.isRhomboid)
    }
}
