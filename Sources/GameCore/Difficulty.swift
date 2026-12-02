import Foundation

/// How well the computer opponent plays. Every level uses the same rules engine and sees only
/// what a player would see: the levels differ in judgement, never in information or dice.
public enum AIDifficulty: String, Codable, CaseIterable, Sendable {
    case recruit, veteran, commander, fieldMarshal

    public var displayName: String {
        switch self {
        case .recruit: return "Recruit"
        case .veteran: return "Veteran"
        case .commander: return "Commander"
        case .fieldMarshal: return "Field Marshal"
        }
    }

    public var summary: String {
        switch self {
        case .recruit: return "Plays whatever card comes to hand, keeps its combat cards in its pocket and rarely presses an attack."
        case .veteran: return "Chooses its cards sensibly and uses combat cards on its own turn, but does not answer yours."
        case .commander: return "The full opponent: combat cards, reactions, cross fire and artillery, weighing risk against gain."
        case .fieldMarshal: return "As Commander, but concentrates fire on weakened units, fights harder for objectives and guards its own."
        }
    }

    public var weights: SimpleAI.Weights {
        var w = SimpleAI.Weights()
        switch self {
        case .recruit:
            w.risk = 0.15; w.push = 0.15; w.minAttack = 0.35; w.minMove = 0.4
            w.usesCombatCards = false; w.reacts = false; w.crossFires = false; w.cardNoise = 45; w.fortifies = false
            w.objective = 0.5
        case .veteran:
            w.risk = 0.3; w.push = 0.22; w.minAttack = 0.2; w.minMove = 0.25
            w.reacts = false; w.crossFires = false; w.cardNoise = 10
        case .commander:
            break
        case .fieldMarshal:
            w.risk = 0.42; w.push = 0.28; w.minAttack = 0.1; w.minMove = 0.15
            w.focus = 0.35; w.objective = 1.6
        }
        return w
    }
}
