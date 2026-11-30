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
    /// Faces of the most recent dice roll and whether it was close combat (for the dice readout).
    @Published private(set) var lastRoll: [DieFace] = []
    @Published private(set) var lastRollClose = false
    @Published private(set) var aiThinking = false
    @Published var handHidden = false
    /// A card the player has picked up but not yet played (previewed on the map).
    @Published private(set) var selectedCardID: String? = nil
    /// True while the opening bombardment plays; the player takes control afterwards.
    @Published private(set) var introPlaying = false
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
        commonInit(intro: true)
    }

    init(mode: Mode, restoring saved: GameState) {
        self.mode = mode
        self.scenario = Scenarios.demo
        state = saved
        scene = BattleScene(size: CGSize(width: 1100, height: 760))
        commonInit(intro: false)
    }

    private func commonInit(intro: Bool) {
        scene.configure(map: state.map)
        scene.onHexClick = { [weak self] c in self?.hexClicked(c) }
        scene.onHexHover = { [weak self] c in self?.hoveredHex = c }
        refresh()
        if intro && animationSpeed > 0 {
            introPlaying = true
            scene.playOpeningBombardment { [weak self] in self?.introFinished() }
        } else if isAITurn {
            runAI()
        }
    }

    private func introFinished() {
        introPlaying = false
        refresh()
        if isAITurn { runAI() }
    }

    // MARK: Derived

    var viewingSide: Side { mode == .vsAI ? humanSide : state.activeSide }
    var isAITurn: Bool { mode == .vsAI && state.activeSide != humanSide && state.winner == nil }
    var isHumanTurn: Bool { !isAITurn && state.winner == nil && !introPlaying }
    var canPlayCards: Bool {
        isHumanTurn && !handHidden && state.phase == .playCard && viewingSide == state.activeSide
    }
    var selectedCard: CommandCard? {
        guard canPlayCards, let id = selectedCardID else { return nil }
        return visibleHand.first { $0.id == id }
    }
    /// The player's own ordering of their hand (display only; the rules don't care about order).
    @Published private var handOrder: [Side: [String]] = [:]

    var visibleHand: [CommandCard] {
        guard !handHidden else { return [] }
        let cards = state.hand(viewingSide)
        let order = handOrder[viewingSide] ?? []
        // Cards the player has placed keep their place; newly drawn cards go to the end.
        return cards.enumerated().sorted { a, b in
            let ia = order.firstIndex(of: a.element.id) ?? (order.count + a.offset)
            let ib = order.firstIndex(of: b.element.id) ?? (order.count + b.offset)
            return ia < ib
        }.map(\.element)
    }

    /// Bring a card to the front of the hand (the last, fully visible card of the stack).
    func bringToFront(_ card: CommandCard) {
        moveCard(card, toSlot: visibleHand.count)
    }

    /// Put down a card that was picked up but not played.
    func putDownCard() {
        guard selectedCardID != nil else { return }
        selectedCardID = nil
        refresh()
    }

    /// Move a card to a new slot in the hand.
    func moveCard(_ card: CommandCard, toSlot slot: Int) {
        var ids = visibleHand.map(\.id)
        guard let from = ids.firstIndex(of: card.id) else { return }
        ids.remove(at: from)
        let target = slot > from ? slot - 1 : slot
        ids.insert(card.id, at: max(0, min(target, ids.count)))
        handOrder[viewingSide] = ids
    }
    var selectedUnit: BattleUnit? { selectedUnitID.flatMap { state.unit($0) } }
    /// A Gaining Ground offer the human player must answer.
    var advanceOffer: PendingAdvance? { isHumanTurn && !handHidden ? state.pendingAdvance : nil }

    var phaseDescription: String {
        if let w = state.winner { return "Battle over — \(w.displayName) victorious" }
        switch state.phase {
        case .playCard:
            if introPlaying { return "Preparatory bombardment…" }
            if let c = selectedCard {
                let inSector = state.units.filter { u in
                    u.side == viewingSide && c.sectors.contains { $0.contains(col: u.position.col, mapWidth: state.map.width, for: viewingSide) }
                }.count
                let limit = c.count >= 99 ? inSector : min(c.totalOrders, inSector)
                return "1 · \(c.name): orders \(limit) of \(inSector) units in range"
            }
            return "1 · Play a Command Card"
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
        case .playCard:
            if selectedCard != nil {
                return "Highlighted sectors and gold-ringed units show what this card would order. Release over the map to play it; release elsewhere to put it back."
            }
            return "Hover a Command Card to read it; click to bring it to the front of your hand. Drag it onto the map to play it: its sectors and units light up as you drag. It sets which sector you may order units in and how many."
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
        guard canPlayCards else { return }
        selectedCardID = nil
        send(.playCard(card.id))
    }

    /// Pick up (or put down) a card to preview which sectors and units it would order.
    func selectCard(_ card: CommandCard) {
        guard canPlayCards else { return }
        selectedCardID = selectedCardID == card.id ? nil : card.id
        refresh()
    }

    /// Pick up a card without toggling (used when a drag starts).
    func pickUpCard(_ card: CommandCard) {
        guard canPlayCards, selectedCardID != card.id else { return }
        selectedCardID = card.id
        refresh()
    }

    func playSelectedCard() {
        if let c = selectedCard { playCard(c) }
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
        selectedCardID = nil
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
                lastRoll = f.map(DieFace.init(roll:))
                if let au = state.unit(a), let tu = state.unit(t) {
                    lastRollClose = au.position.distance(to: tu.position) == 1
                }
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
        // While a card is picked up but not played, preview its sectors and the units it could order.
        if let card = selectedCard {
            let side = viewingSide
            let candidates = state.units.filter { u in
                u.side == side && card.sectors.contains { $0.contains(col: u.position.col, mapWidth: state.map.width, for: side) }
            }
            scene.sync(state: state, moves: [], targets: [], selected: nil, sectors: card.sectors,
                       sectorSide: side, previewUnits: Set(candidates.map(\.id)))
            return
        }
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
                // Let the player watch dice land and casualties fall before the next order.
                let base = self.animationSpeed <= 0 ? 0.05 : 0.45 / self.animationSpeed
                let pause = max(base, self.scene.busyRemaining + (self.animationSpeed > 0 ? 0.9 / self.animationSpeed : 0))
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
