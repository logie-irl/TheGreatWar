import SwiftUI
import AppKit
import SpriteKit
import GameCore

struct BattleView: View {
    @ObservedObject var vm: GameViewModel
    var onExit: () -> Void
    @AppStorage("panel.sidebar") private var sidebarOpen = true
    @AppStorage("panel.hand") private var showHand = true
    @AppStorage("panel.combat") private var showCombat = true
    @AppStorage("panel.artillery") private var showArtillery = true
    @AppStorage("sound.enabled") private var soundOn = true
    @AppStorage("sound.volume") private var soundVolume = 0.8
    @AppStorage("panel.unit") private var showUnit = true
    @AppStorage("panel.phase") private var showPhase = true
    @AppStorage("panel.objectives") private var showObjectives = false
    @AppStorage("panel.lastCombat") private var showLastCombat = true
    @AppStorage("panel.log") private var showLog = false
    @State private var previewCard: CommandCard?
    @State private var previewCombat: CombatCard?
    @State private var dragCard: CommandCard?
    @State private var dragLocation: CGPoint = .zero
    @State private var battlefieldFrame: CGRect = .zero
    @State private var handFrame: CGRect = .zero
    private static let space = "battleScreen"

    private var dragOverBattlefield: Bool { dragCard != nil && battlefieldFrame.contains(dragLocation) && vm.canPlayCards }

    /// The hand slot a dragged card would drop into, if it is over the hand.
    private var insertionSlot: Int? {
        guard dragCard != nil, handFrame.insetBy(dx: -30, dy: -20).contains(dragLocation) else { return nil }
        let hand = vm.visibleHand
        let selectedIndex = hand.firstIndex { $0.id == vm.selectedCardID }
        return HandColumn.slot(atLocalY: dragLocation.y - handFrame.minY, count: hand.count, selectedIndex: selectedIndex)
    }

    static let sidebarWidth: CGFloat = 300

    var body: some View {
        VStack(spacing: 0) {
            topBar
            HStack(spacing: 0) {
                // Everything except the map lives in one column on the left.
                if sidebarOpen {
                    sidebar
                        .frame(width: Self.sidebarWidth)
                        .transition(.move(edge: .leading))
                    Rectangle().fill(Color.black.opacity(0.6)).frame(width: 1)
                }
                // The battlefield takes the full height and all remaining width.
                ZStack {
                    SpriteView(scene: vm.scene, preferredFramesPerSecond: 60)
                        .accessibilityLabel("Battlefield")
                    if let c = dragCard, vm.canPlayCards, insertionSlot == nil {
                        // Drop zone feedback while a card is dragged out of the hand.
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(Palette.accent.opacity(dragOverBattlefield ? 0.9 : 0.35),
                                          style: StrokeStyle(lineWidth: dragOverBattlefield ? 4 : 2, dash: dragOverBattlefield ? [] : [10, 8]))
                            .padding(6)
                            .allowsHitTesting(false)
                        VStack {
                            Text(dragOverBattlefield ? "Release to play \(c.name)" : "Drag onto the battlefield to play · or back into your hand to reorder")
                                .font(Palette.title(14)).foregroundStyle(Palette.accent)
                                .padding(.horizontal, 14).padding(.vertical, 7)
                                .background(Capsule().fill(Color.black.opacity(0.7)))
                                .padding(.top, 14)
                            Spacer()
                        }
                        .allowsHitTesting(false)
                    }
                    VStack {
                        Spacer()
                        if !vm.message.isEmpty {
                            Text(vm.message)
                                .font(Palette.body(13)).foregroundStyle(Palette.text)
                                .padding(.horizontal, 14).padding(.vertical, 8)
                                .background(Capsule().fill(Color.red.opacity(0.45)))
                                .padding(.bottom, 12)
                        }
                    }
                    if let c = previewCard, dragCard == nil {
                        // Hovered card shown large over the middle of the map; ignores the mouse.
                        VStack(spacing: 10) {
                            CardFace(card: c, highlighted: c.id == vm.selectedCardID)
                                .scaleEffect(1.8)
                                .frame(width: CardFace.size.width * 1.8, height: CardFace.size.height * 1.8)
                                .shadow(color: .black.opacity(0.7), radius: 24, y: 10)
                            Text(vm.canPlayCards ? "Click to bring to front · drag onto the map to play"
                                                 : "Click to bring to front · not your turn to play a card")
                                .font(Palette.body(12)).foregroundStyle(Palette.text)
                                .padding(.horizontal, 12).padding(.vertical, 5)
                                .background(Capsule().fill(Color.black.opacity(0.7)))
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .allowsHitTesting(false)
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                    }
                    if let c = previewCombat, dragCard == nil {
                        CombatCardFace(card: c)
                            .scaleEffect(1.8)
                            .frame(width: CardFace.size.width * 1.8, height: CardFace.size.height * 1.8)
                            .shadow(color: .black.opacity(0.7), radius: 24, y: 10)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .allowsHitTesting(false)
                            .transition(.opacity)
                    }
                    if vm.introPlaying { bombardmentTitle }
                    if let b = vm.cardBanner { cardBannerView(b) }
                    if let pa = vm.advanceOffer { VStack { Spacer(); advancePrompt(pa) } }
                    if let r = vm.reactionOffer { VStack { Spacer(); reactionPrompt(r) } }
                    if let b = vm.bomberPlacement { VStack { bomberPrompt(b); Spacer() } }
                    if !vm.reconChoice.isEmpty { reconOverlay }
                    if vm.awaitingEnemyReaction {
                        VStack { Spacer(); Text("Enemy deciding whether to answer…").font(Palette.body(12)).foregroundStyle(Palette.text)
                            .padding(.horizontal, 12).padding(.vertical, 6).background(Capsule().fill(Color.black.opacity(0.7))).padding(.bottom, 52) }
                            .allowsHitTesting(false)
                    }
                    if vm.outOfOrders && !vm.endTurnChoiceOpen && vm.advanceOffer == nil {
                        VStack { Spacer(); HStack { Spacer(); outOfOrdersButton } }
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                    if vm.endTurnChoiceOpen { endTurnChoice }
                    if let w = vm.state.winner { victoryBanner(w) }
                }
                .clipped()
                .background(GeometryReader { g in
                    Color.clear
                        .onAppear { battlefieldFrame = g.frame(in: .named(Self.space)) }
                        .onChange(of: g.frame(in: .named(Self.space))) { _, f in battlefieldFrame = f }
                })
            }
        }
        .coordinateSpace(name: Self.space)
        .overlay(alignment: .topLeading) {
            if let c = dragCard {
                // The card follows the pointer while dragged.
                CardFace(card: c, highlighted: dragOverBattlefield)
                    .scaleEffect(0.85)
                    .rotationEffect(.degrees(dragOverBattlefield ? 0 : -4))
                    .shadow(color: .black.opacity(0.6), radius: 14, y: 8)
                    .position(dragLocation)
                    .allowsHitTesting(false)
            }
        }
        .background(Color(red: 0.07, green: 0.08, blue: 0.07))
        .overlay { if vm.handHidden { handoverCurtain } }
        .animation(.easeInOut(duration: 0.2), value: sidebarOpen)
        .animation(.easeOut(duration: 0.12), value: previewCard?.id)
        .animation(.easeOut(duration: 0.12), value: previewCombat?.id)
        .animation(.spring(duration: 0.35), value: vm.outOfOrders)
        .animation(.easeInOut(duration: 0.25), value: vm.cardBanner)
        .animation(.easeInOut(duration: 0.5), value: vm.introPlaying)
        .onAppear {
            vm.scene.setInsets(left: 0, right: 0)
            SoundFX.shared.startAmbience()
        }
        .onDisappear { SoundFX.shared.stopAmbience() }
        .onChange(of: soundOn) { _, on in
            if on { SoundFX.shared.startAmbience() } else { SoundFX.shared.stopAll(); SoundFX.shared.stopAmbience() }
        }

    }

    // MARK: Top bar

    private var topBar: some View {
        HStack(spacing: 18) {
            Button { sidebarOpen.toggle() } label: { Image(systemName: "sidebar.left") }
                .keyboardShortcut("[", modifiers: .command).help("Show or hide the side panel (⌘[)")
            Text(vm.state.scenarioName.uppercased()).font(Palette.title(15)).foregroundStyle(Palette.accent)
            Divider().frame(height: 18)
            Label("Turn \(vm.state.turn)", systemImage: "clock").help("Current turn")
            HStack(spacing: 6) {
                SideEmblem(side: vm.state.activeSide, height: 12)
                Text(vm.sideName(vm.state.activeSide))
            }.help("Active player")
            if vm.aiThinking { ProgressView().controlSize(.small) }
            Spacer()
            medalTrack(.british)
            medalTrack(.german)
            Label("HQ \(vm.state.hqCount(vm.viewingSide))", systemImage: "star.square").foregroundStyle(Palette.accent)
                .help("HQ tokens: pay for Combat Cards. Earned from HQ dice and at the end of your turn.")
            Menu {
                Toggle("Show grid (G)", isOn: $vm.showGrid)
                Toggle("Sound effects (M)", isOn: $soundOn)
                Picker("Volume", selection: $soundVolume) {
                    Text("Quiet").tag(0.35); Text("Normal").tag(0.8); Text("Loud").tag(1.0)
                }
                Picker("Combat animations", selection: $vm.animationSpeed) {
                    Text("Normal").tag(1.0); Text("Fast").tag(3.0); Text("Off").tag(0.0)
                }
                Button("Reset camera") { vm.scene.resetCamera() }
                Button("Open card pictures folder…") { CardArt.shared.revealFolder() }
                Divider()
                Button("Save & exit to menu") { vm.save(); onExit() }
            } label: { Image(systemName: "gearshape") }
                .menuIndicator(.hidden).fixedSize()
            Button("Toggle sound") { soundOn.toggle() }.keyboardShortcut("m", modifiers: [])
                .opacity(0).frame(width: 1, height: 1).accessibilityHidden(true)
            Button("Toggle grid") { vm.showGrid.toggle() }.keyboardShortcut("g", modifiers: [])
                .opacity(0).frame(width: 1, height: 1).accessibilityHidden(true)
            Button("Toggle hand") { showHand.toggle() }.keyboardShortcut("c", modifiers: [])
                .opacity(0).frame(width: 1, height: 1).accessibilityHidden(true)
        }
        .font(Palette.body(13))
        .foregroundStyle(Palette.text)
        .padding(.horizontal, 14).padding(.vertical, 8)
        .background(Palette.panel)
    }

    private func medalTrack(_ side: Side) -> some View {
        HStack(spacing: 3) {
            SideEmblem(side: side, height: 12)
            // Kill medals first (medal), then objective medals (star), then empty slots.
            let objectives = vm.objectiveMedals(side)
            let kills = max(0, vm.state.medalCount(side) - objectives)
            ForEach(0..<vm.state.rules.medalsToWin, id: \.self) { i in
                if i < kills {
                    Image(systemName: "medal.fill").foregroundStyle(Palette.accent)
                } else if i < kills + objectives {
                    Image(systemName: "star.circle.fill").foregroundStyle(Color(red: 0.95, green: 0.82, blue: 0.4))
                } else {
                    Image(systemName: "medal").foregroundStyle(Palette.dim.opacity(0.5))
                }
            }
        }
        .help("\(vm.sideName(side)): \(vm.state.medalCount(side)) of \(vm.state.rules.medalsToWin) Victory Medals — \(max(0, vm.state.medalCount(side) - vm.objectiveMedals(side))) for units wiped out (medal), \(vm.objectiveMedals(side)) for objectives held (star). A unit only gives a medal when its last figure falls.")
        .accessibilityElement(children: .combine)
    }

    // MARK: Sidebar

    private var sidebar: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    collapsible("Phase", isOpen: $showPhase) {
                        Text(vm.phaseDescription).font(Palette.title(13)).foregroundStyle(Palette.accent)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(vm.contextHelp).font(Palette.body(12)).foregroundStyle(Palette.dim)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    collapsible("Command cards", isOpen: $showHand) { handSection }
                    collapsible("Combat cards · \(vm.state.hqCount(vm.mode == .vsAI ? vm.humanSide : vm.state.activeSide)) HQ", isOpen: $showCombat) { combatSection }
                    if vm.artilleryStrength > 0 || vm.state.scenarioRules.artilleryStrength(vm.viewingSide) > 0 {
                        collapsible("Reserve artillery", isOpen: $showArtillery) { artillerySection }
                    }
                    collapsible("Unit & terrain", isOpen: $showUnit) { unitSection }
                    collapsible("Objectives", isOpen: $showObjectives) {
                        ForEach(vm.scenario.objectives, id: \.self) {
                            Text("• \($0)").font(Palette.body(12)).foregroundStyle(Palette.text)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        ForEach(Array(vm.state.objectives.enumerated()), id: \.offset) { i, o in
                            HStack(spacing: 6) {
                                if let h = vm.state.objectiveHolders[i] { SideEmblem(side: h, height: 10) }
                                else { Image(systemName: "circle.dotted").font(.system(size: 10)).foregroundStyle(Palette.dim) }
                                Text("\(o.name) — \(o.value) medal\(o.value == 1 ? "" : "s")\(vm.state.objectiveHolders[i].map { ", held by \(vm.sideName($0))" } ?? "")")
                                    .font(Palette.body(11)).foregroundStyle(Palette.dim)
                            }
                        }
                        ForEach(vm.scenario.specialRules ?? [], id: \.self) {
                            Text("▸ \($0)").font(Palette.body(11)).foregroundStyle(Palette.accent.opacity(0.85))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    if !vm.lastCombat.isEmpty {
                        collapsible("Last combat", isOpen: $showLastCombat) {
                            if !vm.lastRoll.isEmpty { DiceReadout(faces: vm.lastRoll, close: vm.lastRollClose) }
                            Text(vm.lastCombat).font(Palette.body(12)).foregroundStyle(Palette.text)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    collapsible("Battle log", isOpen: $showLog) {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(Array(vm.state.log.suffix(40).reversed().enumerated()), id: \.offset) { _, line in
                                Text(line).font(Palette.body(11)).foregroundStyle(Palette.dim)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(12)
            }
            actionBar
        }
        .background(Palette.panel)
    }

    /// Hand cascade on the left, the card in play and deck counts beside it.
    private var handSection: some View {
        HStack(alignment: .top, spacing: 10) {
            HandColumn(cards: vm.visibleHand, enabled: vm.canPlayCards, selectedID: vm.selectedCardID,
                       draggingID: dragCard?.id, insertionIndex: insertionSlot, coordinateSpace: Self.space,
                       hovered: $previewCard,
                       onSelect: { vm.bringToFront($0) }, onPlay: { vm.playCard($0) },
                       onDragChanged: { card, location in
                           dragCard = card
                           dragLocation = location
                           // Over the map, light up its sectors and units; back off the map, put them out.
                           if battlefieldFrame.contains(location) { vm.pickUpCard(card) } else { vm.putDownCard() }
                       },
                       onDragEnded: { card, location in
                           dragLocation = location
                           let slot = insertionSlot
                           let dropped = battlefieldFrame.contains(location) && vm.canPlayCards
                           dragCard = nil
                           if let slot {
                               vm.putDownCard()
                               vm.moveCard(card, toSlot: slot)       // reorder within the hand
                           } else if dropped {
                               vm.playCard(card)                     // play onto the map
                           } else {
                               vm.putDownCard()                      // dropped elsewhere: no change
                           }
                       })
            .onPreferenceChange(HandFrameKey.self) { handFrame = $0 }
            VStack(alignment: .leading, spacing: 6) {
                Text(vm.state.activeCard == nil ? "NO CARD\nIN PLAY" : "IN PLAY")
                    .font(Palette.title(8)).foregroundStyle(Palette.dim)
                if let c = vm.state.activeCard {
                    CardFace(card: c).scaleEffect(0.68, anchor: .topLeading)
                        .frame(width: CardFace.size.width * 0.68, height: CardFace.size.height * 0.68, alignment: .topLeading)
                } else {
                    RoundedRectangle(cornerRadius: 6).strokeBorder(Palette.dim.opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .frame(width: CardFace.size.width * 0.68, height: CardFace.size.height * 0.68)
                }
                Text("Deck \(vm.state.commandDeck.count)\nDiscard \(vm.state.commandDiscard.count)")
                    .font(Palette.body(10)).foregroundStyle(Palette.dim)
            }
        }
    }

    /// Combat cards in hand: hover to read, click to play, aim or arm.
    private var combatSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            if vm.combatHand.isEmpty {
                Text("No combat cards. Draw one at the end of your turn instead of taking HQ.")
                    .font(Palette.body(11)).foregroundStyle(Palette.dim).fixedSize(horizontal: false, vertical: true)
            }
            ForEach(vm.combatHand) { c in
                let blocker = vm.combatCardBlocker(c)
                CombatCardRow(card: c, blocker: blocker, active: c.id == vm.targetingCardID || c.id == vm.armedCardID)
                    .onHover { inside in
                        if inside { previewCombat = c } else if previewCombat?.id == c.id { previewCombat = nil }
                    }
                    .onTapGesture { vm.useCombatCard(c) }
                    .help(blocker ?? "Click to play \(c.name)")
            }
            Text("Deck \(vm.state.combatDeck.count) · Discard \(vm.state.combatDiscard.count) · hand limit \(vm.state.rules.combatHandLimit)")
                .font(Palette.body(10)).foregroundStyle(Palette.dim)
        }
    }

    /// Reserve artillery: strength, the Observation Advantage, dice to buy and the fire button.
    private var artillerySection: some View {
        let side = vm.state.activeSide
        let free = GameEngine.freeTargetingDice(for: side, in: vm.state)
        return VStack(alignment: .leading, spacing: 6) {
            statRow("Battery strength", "\(vm.artilleryStrength) dice max")
            if let o = vm.state.scenarioRules.observation {
                statRow("Observation (\(o.name))", vm.observationSide.map { vm.sideName($0) } ?? "No one")
            }
            if vm.artilleryMode {
                Stepper(value: $vm.artilleryDice, in: 1...max(1, vm.maxArtilleryDice)) {
                    Text("Targeting dice: \(vm.artilleryDice) · costs \(max(0, vm.artilleryDice - free)) HQ")
                        .font(Palette.body(12)).foregroundStyle(Palette.text)
                }
            }
            Button { vm.toggleArtillery() } label: {
                Label(vm.artilleryMode ? "Cancel artillery" : "Order artillery (A)", systemImage: "scope")
                    .frame(maxWidth: .infinity)
            }
            .keyboardShortcut("a", modifiers: [.command])
            .disabled(vm.artilleryBlocker != nil && !vm.artilleryMode)
            .help(vm.artilleryBlocker ?? "Uses one order from your card, in the target's section. Fires before any unit battles.")
            if let why = vm.artilleryBlocker, !vm.artilleryMode, vm.isHumanTurn, vm.state.phase == .act {
                Text(why).font(Palette.body(10)).foregroundStyle(Palette.dim).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// Always-visible actions at the foot of the sidebar.
    private var actionBar: some View {
        VStack(spacing: 6) {
            HStack {
                Button { vm.deselect() } label: { Text("Deselect").frame(maxWidth: .infinity) }
                    .keyboardShortcut(.escape, modifiers: [])
                Button { vm.endTurn() } label: { Text("End Turn").frame(maxWidth: .infinity) }
                    .keyboardShortcut(.return, modifiers: [.command])
                    .disabled(!vm.isHumanTurn || vm.state.phase != .act || vm.state.pendingReaction != nil)
                    .help("End your turn: draw a combat card or take HQ (⌘↩)")
                    .buttonStyle(.borderedProminent).tint(Color(red: 0.45, green: 0.38, blue: 0.2))
            }
        }
        .padding(10)
        .background(Color.black.opacity(0.35))
    }

    private var unitSection: some View {
            VStack(alignment: .leading, spacing: 10) {
                if let u = vm.selectedUnit {
                    let def = u.kind.def
                    HStack(spacing: 8) {
                        SideEmblem(side: u.side, height: 13)
                        Text(u.name).font(Palette.title(16)).foregroundStyle(Palette.side(u.side))
                    }
                    statRow("Strength", "\(u.strength) / \(def.maxStrength)")
                    statRow("Movement", "\(def.moveAllowance) hexes")
                    statRow("Range", "\(def.range) hexes")
                    statRow("Dice", def.diceByRange.map(String.init).joined(separator: " / "))
                    statRow("Orders", vm.state.ordered.contains(u.id) ? "Ordered" : "Eligible")
                    sectionTitle("Actions")
                    Text(vm.moves.isEmpty ? "No moves available" : "\(vm.moves.count) hexes reachable (green)")
                        .font(Palette.body(12)).foregroundStyle(Palette.dim)
                    ForEach(vm.attacks, id: \.self) { p in attackCard(p) }
                    if GameEngine.canClearWire(u.id, in: vm.state) {
                        Button { vm.clearWire() } label: { Label("Clear the wire (instead of battling)", systemImage: "scissors").frame(maxWidth: .infinity) }
                    }
                    if !GameEngine.wireTargets(for: u.id, in: vm.state).isEmpty {
                        Text("Red wire hexes can be shelled: a Burst blows the wire away.").font(Palette.body(11)).foregroundStyle(Palette.dim)
                    }
                    if GameEngine.canExit(u.id, in: vm.state) {
                        Button { vm.exitBattlefield() } label: { Label("Break through — exit for a medal", systemImage: "arrow.up.forward.circle").frame(maxWidth: .infinity) }
                            .buttonStyle(.borderedProminent).tint(Color(red: 0.45, green: 0.38, blue: 0.2))
                    }
                } else {
                    Text("No unit selected").foregroundStyle(Palette.dim).font(Palette.body(13))
                }
                if let h = vm.hoveredHex {
                    sectionTitle("Terrain")
                    let r = vm.state.map.rules(at: h)
                    Text(vm.state.map.describe(h)).font(Palette.title(14)).foregroundStyle(Palette.text)
                    statRow("Movement", r.stopsMovement ? "Stops on entry" : "No limit")
                    statRow("Ignores (ranged)", "\(r.ignoreSoldiersRanged) soldier · \(r.ignoreFlagsRanged) flag")
                    statRow("Ignores (close)", "\(r.ignoreSoldiersClose) soldier · \(r.ignoreFlagsClose) flag")
                    statRow("Blocks sight", r.blocksLOS ? "Yes" : (r.elevated ? "Hill: blocks sight past it" : "No"))
                    if vm.state.map.hasWire(h) { statRow("Wire", "Stops movement · −1 die to battle from it") }
                    ForEach(vm.state.objectives.filter { $0.hexes.contains(h) }, id: \.name) { o in
                        statRow("Objective", "\(o.name) · \(o.value) medal\(o.value == 1 ? "" : "s")")
                    }
                    statRow("Your sectors", vm.state.sectors(of: h, for: vm.viewingSide).map(\.rawValue.capitalized).joined(separator: " + "))
                    if let p = vm.attackPreview(on: h) {
                        sectionTitle("Attack preview")
                        attackCard(p)
                    }
                }
            }
    }

    private func attackCard(_ p: AttackPreview) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("\(p.isClose ? "Close combat" : "Fire") on #\(p.targetID) · range \(p.range) · \(p.dice) dice")
                .font(Palette.title(12)).foregroundStyle(Palette.text)
            Text(String(format: "Expected hits %.1f · eliminate %.0f%% · retreat %.0f%% · target %ld figs",
                        p.expectedHits, p.eliminationChance * 100, p.retreatChance * 100, p.targetStrength))
            ForEach(p.notes, id: \.self) { Text("• " + $0) }
        }
        .font(Palette.body(11)).foregroundStyle(Palette.dim)
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 6).fill(Color.red.opacity(0.12)))
    }

    /// A section header that folds its content away.
    private func collapsible<Content: View>(_ title: String, isOpen: Binding<Bool>,
                                            @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Button { isOpen.wrappedValue.toggle() } label: {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.right")
                        .rotationEffect(.degrees(isOpen.wrappedValue ? 90 : 0))
                        .font(.system(size: 9, weight: .bold))
                    Text(title.uppercased()).font(Palette.title(10))
                    Spacer()
                }
                .foregroundStyle(Palette.dim)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(isOpen.wrappedValue ? "Hide \(title.lowercased())" : "Show \(title.lowercased())")
            if isOpen.wrappedValue { content() }
        }
        .animation(.easeInOut(duration: 0.15), value: isOpen.wrappedValue)
    }

    // MARK: Overlays

    private var bombardmentTitle: some View {
        VStack(spacing: 6) {
            Text("PREPARATORY BOMBARDMENT").font(Palette.title(26)).tracking(3).foregroundStyle(Palette.accent)
            Text(vm.state.scenarioName).font(Palette.body(14)).foregroundStyle(Palette.text.opacity(0.85))
        }
        .shadow(color: .black, radius: 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
        .transition(.opacity)
    }

    private func advancePrompt(_ pa: PendingAdvance) -> some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text("GAIN GROUND?").font(Palette.title(14)).foregroundStyle(Palette.accent)
                Text("Advance into the green hex.")
                    .font(Palette.body(12)).foregroundStyle(Palette.text)
            }
            Button("Advance") { vm.advance() }
                .keyboardShortcut("a", modifiers: [])
                .buttonStyle(.borderedProminent).tint(Color(red: 0.45, green: 0.38, blue: 0.2))
            if let fury = vm.furyCard {
                Button("Advance + Battle Fury (\(fury.hqCost) HQ)") { vm.advanceWithFury() }
                    .keyboardShortcut("f", modifiers: [])
                    .buttonStyle(.borderedProminent).tint(Color(red: 0.5, green: 0.12, blue: 0.1))
                    .help("Play Battle Fury: gain ground and close combat once more.")
            }
            Button("Hold") { vm.holdGround() }
                .keyboardShortcut("h", modifiers: [])
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.78)))
        .padding(.bottom, 52)
    }

    private func cardBannerView(_ text: String) -> some View {
        VStack {
            Text(text.uppercased()).font(Palette.title(18)).tracking(2).foregroundStyle(Palette.accent)
                .padding(.horizontal, 18).padding(.vertical, 8)
                .background(Capsule().fill(Color(red: 0.25, green: 0.05, blue: 0.05).opacity(0.85)))
                .overlay(Capsule().strokeBorder(Palette.accent.opacity(0.6), lineWidth: 1))
                .padding(.top, 18)
            Spacer()
        }
        .allowsHitTesting(false)
        .transition(.move(edge: .top).combined(with: .opacity))
    }

    /// Pops up when no unit has a move or attack left.
    private var outOfOrdersButton: some View {
        Button { vm.endTurn() } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text("NO ORDERS LEFT").font(Palette.title(11)).foregroundStyle(Palette.dim)
                HStack(spacing: 8) {
                    Text("End Turn").font(Palette.title(18))
                    Image(systemName: "arrow.right.circle.fill").font(.system(size: 18))
                }
                .foregroundStyle(Palette.text)
            }
            .padding(.horizontal, 18).padding(.vertical, 12)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color(red: 0.45, green: 0.38, blue: 0.2)))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.accent, lineWidth: 1.5))
            .shadow(color: .black.opacity(0.6), radius: 12, y: 4)
        }
        .buttonStyle(.plain)
        .keyboardShortcut(.return, modifiers: [])
        .help("Every unit has done what it can. End your turn (↩)")
        .padding(20)
    }

    private func reactionPrompt(_ r: PendingReaction) -> some View {
        let card = vm.combatHand.first { $0.id == r.cardID }
        return HStack(spacing: 14) {
            if let card { HQBadge(cost: card.hqCost, size: 34) }
            VStack(alignment: .leading, spacing: 2) {
                Text((card?.name ?? "Answer").uppercased() + "?").font(Palette.title(14)).foregroundStyle(Palette.accent)
                Text(r.kind == .battleBack ? "Your unit held in close combat. Battle back with 1 extra die."
                                           : "Your unit held under fire. Fire back with 2 extra dice.")
                    .font(Palette.body(12)).foregroundStyle(Palette.text)
            }
            Button("Play it") { vm.react() }
                .keyboardShortcut("y", modifiers: [])
                .buttonStyle(.borderedProminent).tint(Color(red: 0.5, green: 0.12, blue: 0.1))
            Button("Let it pass") { vm.declineReaction() }
                .keyboardShortcut("n", modifiers: [])
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.82)))
        .padding(.bottom, 52)
    }

    /// End of turn: draw a combat card or take HQ, and optionally turn a card in for 1 HQ.
    private var endTurnChoice: some View {
        EndTurnChoiceView(vm: vm)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.black.opacity(0.45))
            .transition(.opacity)
    }

    private func bomberPrompt(_ b: BomberPlacement) -> some View {
        HStack(spacing: 10) {
            SideEmblem(side: b.side, height: 14)
            Text("SET-UP: \(vm.sideName(b.side).uppercased()) PLACE \(b.count) BOMBER\(b.count == 1 ? "" : "S")").font(Palette.title(14)).foregroundStyle(Palette.accent)
            Text("Click an infantry unit.").font(Palette.body(12)).foregroundStyle(Palette.text)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.8)))
        .padding(.top, 16)
    }

    /// Recon: keep one of the two drawn command cards (or take the Time Pressure medal).
    private var reconOverlay: some View {
        VStack(spacing: 14) {
            Text("RECON — KEEP ONE CARD").font(Palette.title(20)).foregroundStyle(Palette.accent)
            HStack(spacing: 22) {
                ForEach(vm.reconChoice) { c in
                    Button { vm.keepCommandCard(c) } label: { CardFace(card: c) }
                        .buttonStyle(.plain)
                        .help("Keep \(c.name)")
                }
            }
            if vm.canTakeTimePressureMedal {
                Button("Take a Victory Medal instead (time pressure)") { vm.takeTimePressureMedal() }
                    .buttonStyle(.borderedProminent).tint(Color(red: 0.45, green: 0.38, blue: 0.2))
                    .help("You keep only the first card drawn.")
            }
        }
        .padding(24)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.black.opacity(0.88)))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.opacity(0.35))
    }

    private func victoryBanner(_ w: Side) -> some View {
        VStack(spacing: 10) {
            SideEmblem(side: w, height: 40)
            Text("VICTORY").font(Palette.title(44)).foregroundStyle(Palette.accent)
            Text("The \(vm.sideName(w)) carry the field.").font(Palette.body(16)).foregroundStyle(Palette.text)
            Button("Return to menu", action: onExit).buttonStyle(.borderedProminent)
        }
        .padding(30)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.black.opacity(0.75)))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var handoverCurtain: some View {
        ZStack {
            Color.black.opacity(0.92)
            VStack(spacing: 14) {
                SideEmblem(side: vm.state.activeSide, height: 36)
                Text("PASS CONTROL").font(Palette.title(28)).foregroundStyle(Palette.accent)
                Text("\(vm.sideName(vm.state.activeSide)) to command.").font(Palette.body(16)).foregroundStyle(Palette.text)
                Button("Reveal hand") { vm.revealHand() }.buttonStyle(.borderedProminent)
                    .keyboardShortcut(.space, modifiers: [])
            }
        }
    }

    private func sectionTitle(_ s: String) -> some View {
        Text(s.uppercased()).font(Palette.title(10)).foregroundStyle(Palette.dim).padding(.top, 4)
    }

    private func statRow(_ k: String, _ v: String) -> some View {
        HStack { Text(k).foregroundStyle(Palette.dim); Spacer(); Text(v).foregroundStyle(Palette.text) }
            .font(Palette.body(12))
    }
}

/// The end-of-turn panel. Default (Return) is to draw while there is room, else take HQ.
struct EndTurnChoiceView: View {
    @ObservedObject var vm: GameViewModel
    @State private var turnIn: String? = nil

    private var side: Side { vm.state.activeSide }
    private var logistics: CombatCard? {
        vm.state.combatPlayedOnOwnTurn ? nil : vm.state.combatHand(side).first { $0.effect == .improvedLogistics }
    }
    private var canTurnIn: Bool { !vm.state.combatPlayedOnOwnTurn && !vm.state.combatHand(side).isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("END OF TURN").font(Palette.title(20)).foregroundStyle(Palette.accent)
            Text("Replenish: draw a Combat Card, or take HQ tokens to pay for the cards you hold. You have \(vm.state.hqCount(side)) HQ.")
                .font(Palette.body(12)).foregroundStyle(Palette.text).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                Button { vm.confirmEndTurn(EndTurnChoice(takeHQ: false, turnInCardID: turnIn)) } label: {
                    choiceLabel("Draw a card", vm.canDrawCombatCard ? "\(vm.state.combatHand(side).count)/\(vm.state.rules.combatHandLimit) in hand" : "Hand full")
                }
                .disabled(!vm.canDrawCombatCard)
                .keyboardShortcut(vm.canDrawCombatCard ? KeyEquivalent.return : KeyEquivalent("d"), modifiers: [])
                Button { vm.confirmEndTurn(EndTurnChoice(takeHQ: true, turnInCardID: turnIn)) } label: {
                    choiceLabel("Take 2 HQ", "Bank tokens for later")
                }
                .keyboardShortcut(vm.canDrawCombatCard ? KeyEquivalent("h") : KeyEquivalent.return, modifiers: [])
                if let l = logistics, turnIn != l.id {
                    Button { vm.confirmEndTurn(EndTurnChoice(takeHQ: true, logisticsCardID: l.id)) } label: {
                        choiceLabel("Take 4 HQ", "Play Improved Logistics")
                    }
                    .disabled(turnIn != nil)
                }
            }
            .buttonStyle(.plain)
            if canTurnIn {
                Text("ALSO TURN IN A CARD FOR +1 HQ (OPTIONAL)").font(Palette.title(10)).foregroundStyle(Palette.dim)
                HStack(spacing: 6) {
                    ForEach(vm.state.combatHand(side)) { c in
                        Button { turnIn = turnIn == c.id ? nil : c.id } label: {
                            Text(c.name).font(Palette.body(11))
                                .padding(.horizontal, 8).padding(.vertical, 4)
                                .background(Capsule().fill(turnIn == c.id ? Palette.accent.opacity(0.45) : Color.white.opacity(0.08)))
                                .foregroundStyle(Palette.text)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            HStack {
                Spacer()
                Button("Keep playing (Esc)") { vm.endTurnChoiceOpen = false }
            }
        }
        .padding(20)
        .frame(width: 460)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color(red: 0.08, green: 0.08, blue: 0.07).opacity(0.96)))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Palette.accent.opacity(0.5), lineWidth: 1))
        .shadow(color: .black.opacity(0.7), radius: 20, y: 8)
    }

    private func choiceLabel(_ title: String, _ sub: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(Palette.title(15)).foregroundStyle(Palette.text)
            Text(sub).font(Palette.body(10)).foregroundStyle(Palette.dim)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 9).fill(Color(red: 0.45, green: 0.38, blue: 0.2).opacity(0.55)))
        .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(Palette.accent.opacity(0.6), lineWidth: 1))
    }
}
