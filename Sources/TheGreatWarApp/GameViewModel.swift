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
    /// A combat card waiting for the player to click its target unit.
    @Published private(set) var targetingCardID: String? = nil
    /// Hand Grenade / Lice: added to the player's next attack.
    @Published private(set) var armedCardID: String? = nil
    /// The end-of-turn choice (draw a combat card or take HQ) is open.
    @Published var endTurnChoiceOpen = false
    /// True when none of the player's units can still move or attack this turn.
    @Published private(set) var outOfOrders = false
    /// Briefly names a combat card as it is played (by either side).
    @Published private(set) var cardBanner: String? = nil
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
    var isAITurn: Bool {
        mode == .vsAI && state.activeSide != humanSide && state.winner == nil && state.pendingReaction?.side != humanSide
    }
    /// The AI defender is deciding whether to answer the human's attack.
    var awaitingEnemyReaction: Bool {
        mode == .vsAI && state.pendingReaction.map { $0.side != humanSide } ?? false
    }
    var isHumanTurn: Bool { !isAITurn && state.winner == nil && !introPlaying && !awaitingEnemyReaction }
    /// A Butt & Bayonet / Return Fire offer the human must answer (possibly during the enemy's turn).
    var reactionOffer: PendingReaction? {
        guard let r = state.pendingReaction, !introPlaying else { return nil }
        if mode == .vsAI { return r.side == humanSide ? r : nil }
        return r
    }
    /// The combat cards of the player at the screen.
    var combatHand: [CombatCard] {
        guard !handHidden else { return [] }
        return state.combatHand(mode == .vsAI ? humanSide : (state.pendingReaction?.side ?? state.activeSide))
    }
    /// Medals a side currently holds from objectives (the rest are for units wiped out).
    func objectiveMedals(_ side: Side) -> Int {
        state.objectiveHolders.values.filter { $0 == side }.count
    }
    var targetingCard: CombatCard? { targetingCardID.flatMap { id in combatHand.first { $0.id == id } } }
    var armedCard: CombatCard? { armedCardID.flatMap { id in combatHand.first { $0.id == id } } }
    /// Valid targets for the card being aimed.
    var combatTargetIDs: Set<Int> {
        guard let c = targetingCard else { return [] }
        return Set(GameEngine.combatTargets(c, in: state).map(\.id))
    }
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
        SoundFX.shared.play(.cardFlip, volume: 0.7)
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
        if reactionOffer != nil { return "Your unit held its ground. You may answer with a combat card, or let it pass." }
        if awaitingEnemyReaction { return "The enemy is deciding whether to answer your attack…" }
        if isAITurn { return "The enemy is issuing orders…" }
        if let c = targetingCard { return "\(c.name): click a highlighted unit to target it. Esc to cancel." }
        if let c = armedCard { return "\(c.name) is armed: your next \(c.timing == .beforeOwnCloseCombat ? "close combat" : "attack") uses it. Click the card again to disarm." }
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
        SoundFX.shared.play(.cardFlip, volume: 0.6)
        selectedCardID = card.id
        refresh()
    }

    func playSelectedCard() {
        if let c = selectedCard { playCard(c) }
    }

    /// Open the end-of-turn choice (draw a combat card or take HQ).
    func endTurn() {
        guard isHumanTurn, state.phase == .act, state.pendingReaction == nil else { return }
        targetingCardID = nil
        armedCardID = nil
        endTurnChoiceOpen = true
        SoundFX.shared.play(.click, volume: 0.6)
    }

    /// Room to draw another combat card at the end of the turn.
    var canDrawCombatCard: Bool {
        state.combatHand(state.activeSide).count < state.rules.combatHandLimit
            && !(state.combatDeck.isEmpty && state.combatDiscard.isEmpty)
    }

    func confirmEndTurn(_ choice: EndTurnChoice) {
        guard isHumanTurn else { return }
        endTurnChoiceOpen = false
        send(.endTurnChoosing(choice))
        if mode == .hotseat && state.winner == nil { handHidden = true }
    }

    // MARK: Combat cards

    /// Why a combat card can't be used right now (nil if it can).
    func combatCardBlocker(_ c: CombatCard) -> String? {
        let side = state.activeSide
        switch c.timing {
        case .afterEnemyCloseCombat, .afterEnemyRangedCombat:
            return "Played when the enemy attacks one of your units and it holds its ground."
        case .endOfTurn:
            return "Choose it when you end your turn and take HQ."
        default: break
        }
        guard isHumanTurn else { return "Not your turn." }
        if state.phase == .playCard { return "Play a Command Card first." }
        if state.combatPlayedOnOwnTurn { return "You have already played a combat card this turn." }
        if state.hqCount(side) < c.hqCost { return "Needs \(c.hqCost) HQ (you have \(state.hqCount(side)))." }
        if c.timing == .withCommand {
            if !GameEngine.canPlayWithCommand(in: state) { return "Play it with your Command Card, before ordering any unit." }
            if c.effect == .messengerPigeons {
                guard let a = state.activeCard, a.sectors.count == 1, a.count < 99, !a.perSector else {
                    return "Only with a single-section card (Recon, Probe or Attack)."
                }
            }
            if c.effect == .physician && state.hqCount(side) < 1 { return "Needs HQ to spend on recovered figures." }
            if c.effect.targetsUnit && GameEngine.combatTargets(c, in: state).isEmpty { return "No valid target." }
        }
        return nil
    }

    func useCombatCard(_ c: CombatCard) {
        if let why = combatCardBlocker(c) { message = why; return }
        switch c.timing {
        case .withCommand:
            if c.effect.targetsUnit {
                targetingCardID = targetingCardID == c.id ? nil : c.id
                selectedUnitID = nil
                refresh()
            } else {
                send(.playCombatCard(cardID: c.id, targetID: nil))
            }
        case .beforeOwnCloseCombat, .beforeOwnCombat:
            armedCardID = armedCardID == c.id ? nil : c.id
            refresh()
        default:
            break
        }
    }

    func react() {
        guard let r = reactionOffer else { return }
        send(.react(cardID: r.cardID))
    }

    func declineReaction() {
        guard reactionOffer != nil else { return }
        send(.declineReaction)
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
        targetingCardID = nil
        armedCardID = nil
        endTurnChoiceOpen = false
        refresh()
    }

    func hexClicked(_ c: HexCoord) {
        guard isHumanTurn, !handHidden, state.pendingReaction == nil else { return }
        if let pa = advanceOffer, c == pa.to { advance(); return }
        if let card = targetingCard {
            if let u = state.unit(at: c), combatTargetIDs.contains(u.id) {
                targetingCardID = nil
                send(.playCombatCard(cardID: card.id, targetID: u.id))
            } else {
                targetingCardID = nil
                message = "\(card.name) not played."
                refresh()
            }
            return
        }
        if let sel = selectedUnitID {
            if moves[c] != nil { send(.move(unitID: sel, to: c)); return }
            if let p = attackPreview(on: c) {
                if let card = armedCard, p.isClose || card.timing == .beforeOwnCombat {
                    armedCardID = nil
                    send(.attackWithCard(unitID: sel, targetID: p.targetID, cardID: card.id))
                } else {
                    send(.attack(unitID: sel, targetID: p.targetID))
                }
                return
            }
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
            if cmd.endsTurn { selectedUnitID = nil; targetingCardID = nil; armedCardID = nil; save() }
            if let id = selectedUnitID, state.pendingAdvance?.unitID != id, state.unit(id) == nil
                || (GameEngine.legalMoves(for: id, in: state).isEmpty && GameEngine.attackOptions(for: id, in: state).isEmpty) {
                selectedUnitID = nil
            }
        } catch {
            message = error.localizedDescription
        }
        refresh()
        if isAITurn { runAI() }
        if awaitingEnemyReaction { runAIReaction() }
    }

    /// The AI defender answers the human's attack after the dice have landed.
    private func runAIReaction() {
        Task { @MainActor in
            let pause = max(0.3, self.scene.busyRemaining + (self.animationSpeed > 0 ? 0.4 / self.animationSpeed : 0))
            try? await Task.sleep(nanoseconds: UInt64(pause * 1_000_000_000))
            guard self.awaitingEnemyReaction else { return }
            let cmd = SimpleAI.reaction(in: self.state)
            do {
                let events = try GameEngine.apply(cmd, to: &self.state)
                self.scene.play(events: events)
                self.summarise(events)
            } catch {
                self.message = "AI error: \(error.localizedDescription)"
                _ = try? GameEngine.apply(.declineReaction, to: &self.state)
            }
            self.refresh()
        }
    }

    private func showBanner(_ text: String) {
        cardBanner = text
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            if self.cardBanner == text { self.cardBanner = nil }
        }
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
            case .unitDestroyed(let id, let by):
                showBanner("🎖 \(by.displayName) medal: unit #\(id) wiped out")
                parts.append("#\(id) wiped out (last figure) — \(by.displayName) gains a medal.")
            case .objectiveTaken(let name, let side):
                showBanner("★ \(side.displayName) medal: holding \(name)")
                parts.append("\(side.displayName) takes \(name) — objective medal.")
            case .objectiveLost(let name, let side):
                parts.append("\(side.displayName) loses the \(name) medal.")
            case .combatCardPlayed(let side, let name):
                showBanner("\(side.displayName): \(name)")
                parts.append("\(side.displayName) plays \(name).")
            case .combatCardRolled(let name, let t, let f):
                lastRoll = f.map(DieFace.init(roll:))
                lastRollClose = false
                parts.append("\(name) on #\(t): " + f.map { DieFace(roll: $0).symbol }.joined(separator: ", ") + ".")
            case .unitRecovered(let id, let n): parts.append("#\(id) recovers \(n) figure(s).")
            case .unitRemoved(let id): parts.append("#\(id) carried from the field — no medal.")
            case .hqTaken(let side, let n): parts.append("\(side.displayName) takes \(n) HQ.")
            case .reactionOffered(let side, let d):
                if mode == .hotseat || side == humanSide { parts.append("#\(d) may answer with a combat card.") }
            default: break
            }
        }
        if !parts.isEmpty { lastCombat = parts.joined(separator: " ") }
    }

    private func refresh() {
        outOfOrders = computeOutOfOrders()
        if targetingCard != nil {
            let targets = state.units.filter { combatTargetIDs.contains($0.id) }.map(\.position)
            moves = [:]
            attacks = []
            scene.sync(state: state, moves: [], targets: Set(targets), selected: nil, sectors: state.activeCard?.sectors ?? [])
            return
        }
        if let id = selectedUnitID {
            moves = GameEngine.legalMoves(for: id, in: state)
            attacks = GameEngine.attackOptions(for: id, in: state, modifiers: AttackModifiers.forCard(armedCard?.effect))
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

    /// Nothing left to do this turn: every unit that could act has neither a move nor an attack.
    private func computeOutOfOrders() -> Bool {
        guard isHumanTurn, !handHidden, state.phase == .act, state.pendingAdvance == nil, state.pendingReaction == nil
        else { return false }
        let mine = GameEngine.eligibleUnits(in: state).filter { $0.side == state.activeSide }
        return !mine.contains { !GameEngine.legalMoves(for: $0.id, in: state).isEmpty || !GameEngine.attackOptions(for: $0.id, in: state).isEmpty }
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
                    if cmd.endsTurn { self.save() }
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

extension Command {
    var endsTurn: Bool {
        switch self {
        case .endTurn, .endTurnChoosing: return true
        default: return false
        }
    }
}
