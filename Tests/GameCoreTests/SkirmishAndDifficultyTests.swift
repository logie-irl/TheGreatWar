import XCTest
@testable import GameCore

final class SkirmishAndDifficultyTests: XCTestCase {
    func testSkirmishIsTheSameForTheSameSeed() {
        var o = SkirmishOptions()
        o.ground = .village
        o.tanks = true
        o.year = 1918
        let a = Skirmish.make(o, seed: 42), b = Skirmish.make(o, seed: 42), c = Skirmish.make(o, seed: 43)
        XCTAssertEqual(a.rows, b.rows)
        XCTAssertEqual(a.units.count, b.units.count)
        XCTAssertNotEqual(a.rows, c.rows)
        XCTAssertEqual(a.rows.count, 11)
        XCTAssertTrue(a.rows.allSatisfy { $0.count == 12 })
    }

    func testEverySkirmishPlaysAtEveryLevel() {
        for (i, ground) in SkirmishOptions.Ground.allCases.enumerated() {
            for size in SkirmishOptions.Size.allCases {
                var o = SkirmishOptions()
                o.ground = ground
                o.size = size
                o.year = 1914 + (i + size.units) % 5
                o.tanks = true
                o.french = i % 2 == 1
                let sc = Skirmish.make(o, seed: UInt64(100 + i))
                XCTAssertEqual(sc.units.filter { $0.side == .british }.count, size.units, sc.name)
                XCTAssertEqual(sc.units.filter { $0.side == .german }.count, size.units, sc.name)
                XCTAssertEqual(Set(sc.units.map { HexCoord($0.col, $0.row) }).count, sc.units.count, "no two units share a hex")
                var s = GameEngine.newGame(scenario: sc, seed: 7)
                let level = AIDifficulty.allCases[(i + size.units) % AIDifficulty.allCases.count]
                var steps = 0
                // Every command the computer proposes must be legal; a cautious level may not finish in the time allowed.
                while s.winner == nil && steps < 2500 {
                    guard let cmd = SimpleAI.nextCommand(in: s, difficulty: level) else { break }
                    XCTAssertNoThrow(try GameEngine.apply(cmd, to: &s), "\(sc.name) at \(level.displayName): \(cmd)")
                    steps += 1
                }
            }
        }
    }

    func testLevelsDifferInJudgementOnly() {
        XCTAssertFalse(AIDifficulty.recruit.weights.usesCombatCards)
        XCTAssertFalse(AIDifficulty.veteran.weights.reacts)
        XCTAssertTrue(AIDifficulty.commander.weights.reacts)
        XCTAssertGreaterThan(AIDifficulty.fieldMarshal.weights.focus, 0)
        XCTAssertEqual(AIDifficulty.allCases.count, 4)
    }
}

final class CanadianCorpsTests: XCTestCase {
    func testTheCanadiansAreTheBritishArmyUnderTheirOwnFlag() {
        var o = SkirmishOptions()
        o.canadian = true
        let def = Skirmish.make(o, seed: 9)
        XCTAssertEqual(def.nation(of: .british), .canadian)
        let s = GameEngine.newGame(scenario: def, seed: 9)
        XCTAssertEqual(s.nation(of: .british), .canadian)
        XCTAssertEqual(s.nation(of: .german), .german)
        for u in s.units where u.side == .british && u.tank == nil {
            XCTAssertTrue(UnitNames.canadianDivisions.contains { u.name.hasSuffix(", " + $0) }, u.name)
        }
        // Same personnel as the British: everything but the flame-thrower.
        XCTAssertEqual(Specialist.available(to: .canadian), Specialist.available(to: .british))
        XCTAssertEqual(Nation.canadian.parent, .british)
    }

    func testASideNamedCanadianIsTheCanadianCorps() {
        var def = Skirmish.make(SkirmishOptions(), seed: 3)
        XCTAssertEqual(def.nation(of: .british), .british)
        def.britishName = "Canadian"
        XCTAssertEqual(def.nation(of: .british), .canadian)
        def.nations = ["british": .french]
        XCTAssertEqual(def.nation(of: .british), .french, "an explicit nation wins")
    }
}

final class CampaignProgressTests: XCTestCase {
    func testAWinMovesTheFrontForwardAndALossMovesItBack() {
        var c = CampaignProgress(name: "Test", side: .british, length: 3)
        XCTAssertTrue(c.record(sector: 0, won: true, medalsFor: 6, medalsAgainst: 2, seed: 1))
        XCTAssertEqual(c.front, 1)
        XCTAssertTrue(c.record(sector: 1, won: false, medalsFor: 3, medalsAgainst: 6, seed: 2))
        XCTAssertEqual(c.front, 0, "a loss gives up a sector")
        XCTAssertEqual(c.furthest, 1)
        XCTAssertFalse(c.isWon)
        XCTAssertTrue(c.record(sector: 0, won: false, medalsFor: 1, medalsAgainst: 6, seed: 3))
        XCTAssertEqual(c.front, 0, "the front never falls behind the start line")
        XCTAssertEqual(c.defeats, 2)
        XCTAssertEqual(c.medalsFor, 10)
    }

    func testABattleCountsOnceAndOnlyAtTheFront() {
        var c = CampaignProgress(name: "Test", side: .german, length: 2)
        XCTAssertFalse(c.record(sector: 1, won: true, medalsFor: 5, medalsAgainst: 0, seed: 9), "not the sector at the front")
        XCTAssertTrue(c.record(sector: 0, won: true, medalsFor: 5, medalsAgainst: 0, seed: 9))
        XCTAssertFalse(c.record(sector: 0, won: true, medalsFor: 5, medalsAgainst: 0, seed: 9), "the same battle twice")
        XCTAssertTrue(c.record(sector: 1, won: true, medalsFor: 5, medalsAgainst: 4, seed: 10))
        XCTAssertTrue(c.isWon)
        XCTAssertEqual(c.verdict, "A flawless advance")
        XCTAssertFalse(c.record(sector: 2, won: true, medalsFor: 5, medalsAgainst: 4, seed: 11), "nothing after the end")
        let copy = try? JSONDecoder().decode(CampaignProgress.self, from: JSONEncoder().encode(c))
        XCTAssertEqual(copy, c)
    }
}
