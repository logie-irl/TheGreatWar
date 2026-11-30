import Foundation

public enum Phase: String, Codable, Sendable {
    case playCard   // 1. play a Command Card
    case act        // 2-4. order, move and resolve combat (interleaved per unit)
}

public struct MatchRules: Codable, Sendable {
    public var handSize: Int
    public var medalsToWin: Int
    public var firstSide: Side
    public var combatHandLimit: Int = 5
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
    public var objectives: [ObjectiveHex] = []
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

    public func sectors(of c: HexCoord, for side: Side) -> [Sector] {
        Sector.allCases.filter { $0.contains(col: c.col, mapWidth: map.width, for: side) }
    }
}
