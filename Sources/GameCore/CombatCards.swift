import Foundation

// MARK: - Combat card model

/// When a combat card may be played.
public enum CombatTiming: String, Codable, Sendable {
    case withCommand            // alongside your command card, before any unit is ordered
    case beforeOwnCloseCombat   // declared with one of your close combats
    case beforeOwnCombat        // declared with one of your combats (ranged or close)
    case afterEnemyCloseCombat  // reaction: after the opponent's close combat is resolved
    case afterEnemyRangedCombat // reaction: after the opponent's ranged combat is resolved
    case endOfTurn              // when taking HQ at the end of your turn
    case afterOwnCloseCombat    // after one of your close combats succeeds (Battle Fury)

    public var label: String {
        switch self {
        case .withCommand: return "Play with your command card"
        case .beforeOwnCloseCombat: return "Play with a close combat"
        case .beforeOwnCombat: return "Play with a combat"
        case .afterEnemyCloseCombat: return "Reaction · enemy close combat"
        case .afterEnemyRangedCombat: return "Reaction · enemy ranged fire"
        case .endOfTurn: return "End of turn"
        case .afterOwnCloseCombat: return "After a successful close combat"
        }
    }
}

/// What a combat card does. Only effects the engine implements are dealt into the deck.
public enum CombatEffect: String, Codable, Sendable {
    case machineGunBarrage, mortarBarrage, messengerPigeons, gasAttack, threeOnAMatch
    case physician, stretcherBearer, handGrenade, lice, buttAndBayonet, returnFire, improvedLogistics
    case battleFury

    /// Cards that need a unit chosen as their target when played.
    public var targetsUnit: Bool { self == .threeOnAMatch || self == .physician || self == .stretcherBearer }
}

public struct CombatCardDefinition: Codable, Sendable {
    public var id: String
    public var name: String
    public var text: String
    public var hqCost: Int
    public var copies: Int
    public var timing: CombatTiming
    public var effect: CombatEffect
}

public struct CombatCard: Codable, Identifiable, Sendable, Equatable {
    public var id: String          // instance id, e.g. "hand_grenade#1"
    public var name: String
    public var text: String
    public var hqCost: Int
    public var timing: CombatTiming
    public var effect: CombatEffect
    public var definitionID: String { String(id.split(separator: "#").first ?? Substring(id)) }
}

public enum CombatLibrary {
    /// Base-game combat cards the engine implements (20 of the deck's 39–40 cards).
    /// Names are the published titles; effect text is paraphrased. Copies follow the fan-site card
    /// list. ⚠ HQ costs are NOT published in the sources we could read: these are placeholders —
    /// correct them from the physical cards (or a combat.json in the Card Pictures folder).
    static let json = #"""
    [
     {"id":"machine_gun_barrage","name":"Machine Gun Barrage","text":"Ordered machine guns may battle twice this turn and roll 1 extra die. They may not move.","hqCost":2,"copies":3,"timing":"withCommand","effect":"machineGunBarrage"},
     {"id":"mortar_barrage","name":"Mortar Barrage","text":"Ordered mortars may make two ranged attacks this turn and roll 1 extra die.","hqCost":2,"copies":2,"timing":"withCommand","effect":"mortarBarrage"},
     {"id":"messenger_pigeons","name":"Messenger Pigeons","text":"With a Recon, Probe or Attack card: also order 1 unit in each of the other two sections.","hqCost":2,"copies":1,"timing":"withCommand","effect":"messengerPigeons"},
     {"id":"gas_attack","name":"Gas Attack","text":"This turn, enemy units you fire on cannot ignore flags.","hqCost":2,"copies":1,"timing":"withCommand","effect":"gasAttack"},
     {"id":"three_on_a_match","name":"Three on a Match","text":"Choose an enemy unit and roll 1 die: a Soldier or Burst scores a hit.","hqCost":1,"copies":1,"timing":"withCommand","effect":"threeOnAMatch"},
     {"id":"physician","name":"Physician","text":"Choose one of your damaged units: it recovers 1 figure for each HQ token you spend.","hqCost":0,"copies":1,"timing":"withCommand","effect":"physician"},
     {"id":"stretcher_bearer","name":"Stretcher Bearer","text":"Remove any one unit from the battlefield. An enemy unit removed this way gives no medal.","hqCost":3,"copies":1,"timing":"withCommand","effect":"stretcherBearer"},
     {"id":"hand_grenade","name":"Hand Grenade","text":"Roll 2 extra dice in one close combat.","hqCost":1,"copies":1,"timing":"beforeOwnCloseCombat","effect":"handGrenade"},
     {"id":"lice","name":"Lice","text":"The target of one of your attacks cannot ignore flags.","hqCost":1,"copies":1,"timing":"beforeOwnCombat","effect":"lice"},
     {"id":"butt_and_bayonet","name":"Butt & Bayonet","text":"After an enemy close combat, if your unit is neither eliminated nor forced back, it battles back with 1 extra die.","hqCost":1,"copies":5,"timing":"afterEnemyCloseCombat","effect":"buttAndBayonet"},
     {"id":"return_fire","name":"Return Fire","text":"After enemy ranged fire, if your unit is neither eliminated nor forced back and not adjacent to an enemy, it fires back with 2 extra dice.","hqCost":1,"copies":2,"timing":"afterEnemyRangedCombat","effect":"returnFire"},
     {"id":"improved_logistics","name":"Improved Logistics","text":"When you take HQ at the end of your turn, take 4 instead of 2.","hqCost":0,"copies":1,"timing":"endOfTurn","effect":"improvedLogistics"},
     {"id":"battle_fury","name":"Battle Fury","text":"After one of your infantry units eliminates or forces back the enemy in close combat, it gains ground and may close combat once more.","hqCost":1,"copies":2,"timing":"afterOwnCloseCombat","effect":"battleFury"}
    ]
    """#

    public static var standard: [CombatCardDefinition] {
        guard let data = json.data(using: .utf8),
              let defs = try? JSONDecoder().decode([CombatCardDefinition].self, from: data) else { return [] }
        return defs
    }

    public static func load(from url: URL) throws -> [CombatCardDefinition] {
        let defs = try JSONDecoder().decode([CombatCardDefinition].self, from: Data(contentsOf: url))
        guard !defs.isEmpty else { throw CocoaError(.fileReadCorruptFile) }
        return defs
    }

    public static func makeDeck(from defs: [CombatCardDefinition]) -> [CombatCard] {
        defs.flatMap { d in
            (1...max(1, d.copies)).map { n in
                CombatCard(id: "\(d.id)#\(n)", name: d.name, text: d.text, hqCost: d.hqCost, timing: d.timing, effect: d.effect)
            }
        }
    }
}

/// Modifiers to one attack from cards (or from a reaction).
public struct AttackModifiers: Sendable, Hashable {
    public var extraDice = 0
    public var extraCloseDice = 0          // only if the attack is a close combat (Hand Grenade)
    public var flagsCannotBeIgnored = false
    public var notes: [String] = []
    public init(extraDice: Int = 0, extraCloseDice: Int = 0, flagsCannotBeIgnored: Bool = false, notes: [String] = []) {
        self.extraDice = extraDice
        self.extraCloseDice = extraCloseDice
        self.flagsCannotBeIgnored = flagsCannotBeIgnored
        self.notes = notes
    }

    public static func forCard(_ e: CombatEffect?) -> AttackModifiers {
        switch e {
        case .handGrenade: return AttackModifiers(extraCloseDice: 2, notes: ["Hand Grenade: +2 dice in close combat."])
        case .lice: return AttackModifiers(flagsCannotBeIgnored: true, notes: ["Lice: target cannot ignore flags."])
        default: return AttackModifiers()
        }
    }
}

/// A defender's chance to respond with a reaction card after an enemy attack.
public struct PendingReaction: Codable, Sendable, Equatable {
    public enum Kind: String, Codable, Sendable { case battleBack, returnFire }
    public let side: Side          // the defending (non-active) side that may react
    public let defenderID: Int
    public let attackerID: Int
    public let kind: Kind
    public let cardID: String      // the eligible card in the defender's hand

    public var effect: CombatEffect { kind == .battleBack ? .buttAndBayonet : .returnFire }
}

/// The player's end-of-turn choice.
public struct EndTurnChoice: Codable, Sendable, Equatable {
    public var takeHQ: Bool                 // false: draw a combat card instead
    public var turnInCardID: String?        // discard a combat card for 1 HQ (only if none played this turn)
    public var logisticsCardID: String?     // Improved Logistics: take 4 HQ instead of 2
    public init(takeHQ: Bool, turnInCardID: String? = nil, logisticsCardID: String? = nil) {
        self.takeHQ = takeHQ
        self.turnInCardID = turnInCardID
        self.logisticsCardID = logisticsCardID
    }
}
