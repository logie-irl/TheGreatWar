import SwiftUI
import SpriteKit
import GameCore

/// Bridges UI intent to validated engine Commands. Holds no rules of its own.
@MainActor
final class GameViewModel: ObservableObject {
    enum Mode { case vsAI, hotseat }

    @Published private(set) var state: GameState
    @Published private(set) var selectedUnitID: Int? = nil
    @Published private(set) var moves: [HexCoord: Int] = [:]
    @Published private(set) var attacks: [AttackPreview] = []
    @Published var hoveredHex: HexCoord? = nil
    @Published var message: String = ""
    @Published var lastCombat: String = ""
    @Published private(set) var aiThinking = false
    @Published var handHidden = false
    @Published var showGrid = true { didSet { scene.showGrid = showGrid } }
    @Published var animationSpeed: Double = 1 { didSet { scene.animationSpeed = animationSpeed } }

    let mode: Mode
    let humanSide: Side = .british
    let scenario: ScenarioDefinition
    let scene: BattleScene

    init(mode: Mode, scenario: ScenarioDefinition = Scenarios.demo, seed: UInt64 = UInt64.random(in: 1...UInt64.max)) {
        self.mode = mode
        self.scenario = scenario
        state = GameEngine.newGame(scenario: scenario, seed: seed, cards: CardArt.shared.deck)
        scene = BattleScene(size: CGSize(width: 1100, height: 760))
        commonInit()
    }

    init(mode: Mode, restoring saved: GameState) {
        self.mode = mode
        self.scenario = Scenarios.demo
        state = saved
        scene = BattleScene(size: CGSize(width: 1100, height: 760))
        commonInit()
    }

    private func commonInit() {
        scene.configure(map: state.map)
        scene.onHexClick = { [weak self] c in self?.hexClicked(c) }
        scene.onHexHover = { [weak self] c in self?.hoveredHex = c }
        refresh()
        if isAITurn { runAI() }
    }

    // MARK: Derived

    var viewingSide: Side { mode == .vsAI ? humanSide : state.activeSide }
    var isAITurn: Bool { mode == .vsAI && state.activeSide != humanSide && state.winner == nil }
    var isHumanTurn: Bool { !isAITurn && state.winner == nil }
    var visibleHand: [CommandCard] { handHidden ? [] : state.hand(viewingSide) }
    var selectedUnit: BattleUnit? { selectedUnitID.flatMap { state.unit($0) } }
    /// A Gaining Ground offer the human player must answer.
    var advanceOffer: PendingAdvance? { isHumanTurn && !handHidden ? state.pendingAdvance : nil }

    var phaseDescription: String {
        if let w = state.winner { return "Battle over — \(w.displayName) victorious" }
        switch state.phase {
        case .playCard: return "1 · Play a Command Card"
        case .act:
            let c = state.activeCard
            let limit = (c?.count ?? 0) >= 99 ? "all" : "\(c?.totalOrders ?? 0)"
            let stage = state.attacked.isEmpty ? "Order & move, then battle" : "Battle"
            return "2-4 · \(stage) (\(state.ordered.count)/\(limit) ordered)"
        }
    }

    var contextHelp: String {
        if state.winner != nil { return "Start a new battle from the menu." }
        if isAITurn { return "The enemy is issuing orders…" }
        switch state.phase {
        case .playCard: return "Choose a Command Card from your hand. It determines which sector you may order units in and how many."
        case .act:
            if let u = selectedUnit {
                let def = u.kind.def
                return "\(def.name): move \(def.moveAndFire) and battle, or move up to \(def.moveAllowance) without battling. Dice by range 1–\(def.range): \(def.diceByRange.map(String.init).joined(separator: "/")). A unit next to an enemy must close-combat it. Forest, wire, buildings and rubble stop movement."
            }
            return state.attacked.isEmpty ? "Click a highlighted unit in an activated sector to move it. Once any unit battles, no more movement is allowed this turn. Gold dots mark ordered units." : "Battle phase: ordered units that have not yet fought may attack. Press End Turn when finished."
        }
    }

    func attackPreview(on hex: HexCoord) -> AttackPreview? { attacks.first { $0.target == hex } }

    // MARK: Intents

    func playCard(_ card: CommandCard) {
        guard isHumanTurn, !handHidden else { return }
        send(.playCard(card.id))
    }

    func endTurn() {
        guard isHumanTurn else { return }
        send(.endTurn)
        if mode == .hotseat && state.winner == nil { handHidden = true }
    }

    func revealHand() { handHidden = false }

    func advance() {
        guard let pa = advanceOffer else { return }
        selectedUnitID = pa.unitID
        send(.advance(unitID: pa.unitID))
    }

    func holdGround() {
        guard advanceOffer != nil else { return }
        send(.holdGround)
    }

    func deselect() {
        selectedUnitID = nil
        refresh()
    }

    func hexClicked(_ c: HexCoord) {
        guard isHumanTurn, !handHidden else { return }
        if let pa = advanceOffer, c == pa.to { advance(); return }
        if let sel = selectedUnitID {
            if moves[c] != nil { send(.move(unitID: sel, to: c)); return }
            if let p = attackPreview(on: c) { send(.attack(unitID: sel, targetID: p.targetID)); return }
        }
        if let u = state.unit(at: c), u.side == state.activeSide {
            if state.phase == .playCard { message = RuleError.mustPlayCard.localizedDescription; return }
            if GameEngine.canAct(u, in: state) {
                selectedUnitID = u.id
                message = ""
            } else {
                message = "That unit cannot be ordered with the current card."
            }
        } else {
            selectedUnitID = nil
        }
        refresh()
    }

    func save() {
        do {
            let url = Self.saveURL
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try SaveGame.encode(state).write(to: url, options: .atomic)
        } catch {
            message = "Autosave failed: \(error.localizedDescription)"
        }
    }

    static var saveURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return base.appendingPathComponent("TheGreatWar/autosave.json")
    }

    static func loadAutosave() -> GameState? {
        guard let d = try? Data(contentsOf: saveURL) else { return nil }
        return try? SaveGame.decode(d)
    }

    // MARK: Engine bridge

    private func send(_ cmd: Command) {
        do {
            let events = try GameEngine.apply(cmd, to: &state)
            scene.play(events: events)
            summarise(events)
            message = ""
            if case .endTurn = cmd { selectedUnitID = nil; save() }
            if let id = selectedUnitID, state.pendingAdvance?.unitID != id, state.unit(id) == nil
                || (GameEngine.legalMoves(for: id, in: state).isEmpty && GameEngine.attackOptions(for: id, in: state).isEmpty) {
                selectedUnitID = nil
            }
        } catch {
            message = error.localizedDescription
        }
        refresh()
        if isAITurn { runAI() }
    }

    private func summarise(_ events: [GameEvent]) {
        var parts: [String] = []
        for e in events {
            switch e {
            case .diceRolled(let a, let t, let f):
                parts.append("#\(a) → #\(t): " + f.map { DieFace(roll: $0).symbol }.joined(separator: ", ") + ".")
            case .unitHit(let id, let h, let r): parts.append("#\(id) loses \(h) figure(s), \(r) left.")
            case .hqGained(_, let n): parts.append("+\(n) HQ.")
            case .unitRetreated(let id, _, _): parts.append("#\(id) fell back.")
            case .unitAdvanced(let id, _, _, let fury): parts.append("#\(id) gained ground\(fury ? " and may attack again (Battle Fury)" : "").")
            case .retreatBlocked(let id): parts.append("#\(id) could not retreat (+1 casualty).")
            case .unitDestroyed(let id, _): parts.append("#\(id) destroyed — medal awarded.")
            default: break
            }
        }
        if !parts.isEmpty { lastCombat = parts.joined(separator: " ") }
    }

    private func refresh() {
        if let id = selectedUnitID {
            moves = GameEngine.legalMoves(for: id, in: state)
            attacks = GameEngine.attackOptions(for: id, in: state)
        } else {
            moves = [:]
            attacks = []
        }
        if let pa = advanceOffer { moves[pa.to] = 0 }
        scene.sync(state: state, moves: Set(moves.keys), targets: Set(attacks.map(\.target)),
                   selected: selectedUnit?.position, sectors: state.activeCard?.sectors ?? [])
    }

    private func runAI() {
        guard !aiThinking else { return }
        aiThinking = true
        Task { @MainActor in
            while self.isAITurn {
                let snapshot = self.state
                let cmd = await Task.detached(priority: .userInitiated) { SimpleAI.nextCommand(in: snapshot) }.value
                let pause = self.animationSpeed <= 0 ? 0.05 : 0.45 / self.animationSpeed
                try? await Task.sleep(nanoseconds: UInt64(pause * 1_000_000_000))
                guard let cmd else { break }
                self.aiThinking = true
                do {
                    let events = try GameEngine.apply(cmd, to: &self.state)
                    self.scene.play(events: events)
                    self.summarise(events)
                    if case .endTurn = cmd { self.save() }
                } catch {
                    self.message = "AI error: \(error.localizedDescription)"
                    break
                }
                self.refresh()
            }
            self.aiThinking = false
        }
    }
}
