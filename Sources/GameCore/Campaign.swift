import Foundation

/// Ties a battle to the campaign it is being fought for, so its result can move the front.
public struct CampaignLink: Codable, Equatable, Sendable {
    public var name: String
    public var sector: Int
    public init(name: String, sector: Int) { self.name = name; self.sector = sector }
}

/// Where a campaign stands. A campaign is a line of sectors, each one a battle. The front sits at
/// the sector to be fought next: a win carries it forward one sector, a loss lets it fall back one
/// (never behind the start line). The campaign is won when the last sector falls.
///
/// This is the game's own framework for linking battles; it changes nothing inside a battle.
public struct CampaignProgress: Codable, Equatable, Sendable {
    public struct BattleResult: Codable, Equatable, Sendable {
        public var sector: Int
        public var won: Bool
        public var medalsFor: Int
        public var medalsAgainst: Int
        public var seed: UInt64
    }

    public var name: String
    public var side: Side
    public var length: Int
    public var front = 0
    public var furthest = 0
    public var results: [BattleResult] = []

    public init(name: String, side: Side, length: Int) {
        self.name = name
        self.side = side
        self.length = max(1, length)
    }

    public var isWon: Bool { front >= length }
    public var battlesFought: Int { results.count }
    public var victories: Int { results.filter(\.won).count }
    public var defeats: Int { results.count - victories }
    public var medalsFor: Int { results.reduce(0) { $0 + $1.medalsFor } }
    public var medalsAgainst: Int { results.reduce(0) { $0 + $1.medalsAgainst } }

    /// Enter a finished battle. Returns false, and changes nothing, when the battle is not the one
    /// at the front or has been entered already (a finished save opened twice).
    @discardableResult
    public mutating func record(sector: Int, won: Bool, medalsFor: Int, medalsAgainst: Int, seed: UInt64) -> Bool {
        guard !isWon, sector == front else { return false }
        guard !results.contains(where: { $0.seed == seed && $0.sector == sector }) else { return false }
        results.append(BattleResult(sector: sector, won: won, medalsFor: medalsFor, medalsAgainst: medalsAgainst, seed: seed))
        front = won ? front + 1 : max(0, front - 1)
        furthest = max(furthest, front)
        return true
    }

    /// A verdict on a finished campaign: fewer lost battles is better.
    public var verdict: String {
        guard isWon else { return "In progress" }
        switch defeats {
        case 0: return "A flawless advance"
        case 1...2: return "A hard-won victory"
        case 3...5: return "A costly victory"
        default: return "A victory of attrition"
        }
    }
}
