import Foundation

public enum Phase: String, Codable, Sendable {
    case playCard   // 1. play a Command Card
    case act        // 2-4. order, move and resolve combat (interleaved per unit)
    case setup      // scenario set-up choices (e.g. placing Bombers) before the first turn
}

public struct MatchRules: Codable, Sendable {
    public var handSize: Int
    public var handSizes: [Side: Int] = [:]          // per side, from the scenario's starting assets
    public var medalsToWin: Int
    public var firstSide: Side
    public var combatHandLimit: Int = 5

    public func handLimit(for side: Side) -> Int { handSizes[side] ?? handSize }
}

/// The complete, authoritative, serialisable game state.
public struct GameState: Codable, Sendable {
    public var scenarioName: String
    public var map: BattleMap
    public var units: [BattleUnit]
    public var rules: MatchRules
    public var activeSide: Side
    public var turn: Int
    public var phase: Phase
    public var hands: [Side: [CommandCard]]
    public var decks: [Side: [CommandCard]]
    public var discards: [Side: [CommandCard]]
    public var activeCard: CommandCard?
    public var ordered: Set<Int>
    public var orderSectors: [Int: Sector] = [:]   // which card sector each ordered unit used
    public var moved: [Int: Int]          // unit id -> hexes moved this turn
    public var attacked: Set<Int>
    public var pendingAdvance: PendingAdvance? = nil
    public var battleFury: Set<Int> = []    // units entitled to one bonus close combat
    public var medals: [Side: Int]
    public var objectives: [MedalObjective] = []
    public var objectiveHolders: [Int: Side] = [:]   // objective index -> side currently credited
    public var hq: [Side: Int]
    // Combat cards: one shared deck and discard pile; each side keeps a hidden hand.
    public var combatHands: [Side: [CombatCard]] = [:]
    public var combatDeck: [CombatCard] = []
    public var combatDiscard: [CombatCard] = []
    public var combatPlayedOnOwnTurn = false     // the active side has played its one card this turn
    public var combatPlayedOnEnemyTurn = false   // the other side has played its one reaction this turn
    public var effects: Set<CombatEffect> = []   // card effects active for the rest of this turn
    public var attackCount: [Int: Int] = [:]     // attacks made this turn (barrages allow two)
    public var pendingReaction: PendingReaction? = nil
    // Scenario rules, reserve artillery and set-up.
    public var scenarioRules = ScenarioRules()
    public var artilleryFired = false              // the reserve artillery fired this turn (battle phase has begun)
    public var pendingReconDraw: [CommandCard] = []    // Recon: two cards drawn, the player keeps one
    public var pendingBombers: [BomberPlacement] = [] // set-up: Bombers still to be placed, in order
    public var exitedUnits: [Int] = []             // units that broke through off the enemy baseline
    public var commandDeck: [CommandCard] = []      // one command deck shared by both players
    public var commandDiscard: [CommandCard] = []
    public var rng: SeededRNG
    public var log: [String]
    public var history: [Command]         // full command record for replays
    public var seed: UInt64
    public var winner: Side?

    public func unit(_ id: Int) -> BattleUnit? { units.first { $0.id == id } }
    public func unit(at c: HexCoord) -> BattleUnit? { units.first { $0.position == c } }
    public func hand(_ side: Side) -> [CommandCard] { hands[side] ?? [] }
    public func medalCount(_ side: Side) -> Int { medals[side] ?? 0 }
    public func hqCount(_ side: Side) -> Int { hq[side] ?? 0 }
    public func combatHand(_ side: Side) -> [CombatCard] { combatHands[side] ?? [] }

    /// Battle (phase 4) has begun this turn: no more movement.
    public var battleStarted: Bool { !attacked.isEmpty || artilleryFired }

    /// The side currently making a set-up or end-of-turn choice (may differ from the active side).
    public var choosingSide: Side {
        if let b = pendingBombers.first { return b.side }
        if let r = pendingReaction { return r.side }
        return activeSide
    }

    public func sideName(_ side: Side) -> String {
        scenarioRules.sideNames[side] ?? (side == .british ? "British" : "German")
    }

    public func sectors(of c: HexCoord, for side: Side) -> [Sector] {
        Sector.allCases.filter { $0.contains(c, mapWidth: map.width, for: side) }
    }
}
