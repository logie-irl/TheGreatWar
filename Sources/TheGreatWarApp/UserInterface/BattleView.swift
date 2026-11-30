import SwiftUI
import AppKit
import SpriteKit
import GameCore

struct BattleView: View {
    @ObservedObject var vm: GameViewModel
    var onExit: () -> Void
    @AppStorage("panel.sidebar") private var sidebarOpen = true
    @AppStorage("panel.hand") private var showHand = true
    @AppStorage("panel.unit") private var showUnit = true
    @AppStorage("panel.phase") private var showPhase = true
    @AppStorage("panel.objectives") private var showObjectives = false
    @AppStorage("panel.lastCombat") private var showLastCombat = true
    @AppStorage("panel.log") private var showLog = false
    @State private var previewCard: CommandCard?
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
                            Text(c.id == vm.selectedCardID ? "Selected · drag onto the map, double-click or press ↩ to play"
                                                            : (vm.canPlayCards ? "Click to select" : "Not your turn to play a card"))
                                .font(Palette.body(12)).foregroundStyle(Palette.text)
                                .padding(.horizontal, 12).padding(.vertical, 5)
                                .background(Capsule().fill(Color.black.opacity(0.7)))
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .allowsHitTesting(false)
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                    }
                    if vm.introPlaying { bombardmentTitle }
                    if let pa = vm.advanceOffer { VStack { Spacer(); advancePrompt(pa) } }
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
        .animation(.easeInOut(duration: 0.5), value: vm.introPlaying)
        .onAppear { vm.scene.setInsets(left: 0, right: 0) }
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
                Circle().fill(Palette.side(vm.state.activeSide)).frame(width: 10, height: 10)
                Text(vm.state.activeSide.displayName)
            }.help("Active player")
            if vm.aiThinking { ProgressView().controlSize(.small) }
            Spacer()
            medalTrack(.british)
            medalTrack(.german)
            Label("HQ \(vm.state.hqCount(vm.viewingSide))", systemImage: "star.square").foregroundStyle(Palette.accent)
                .help("HQ tokens (spent on Combat Cards and artillery in Phase 2)")
            Menu {
                Toggle("Show grid (G)", isOn: $vm.showGrid)
                Picker("Combat animations", selection: $vm.animationSpeed) {
                    Text("Normal").tag(1.0); Text("Fast").tag(3.0); Text("Off").tag(0.0)
                }
                Button("Reset camera") { vm.scene.resetCamera() }
                Button("Open card pictures folder…") { CardArt.shared.revealFolder() }
                Divider()
                Button("Save & exit to menu") { vm.save(); onExit() }
            } label: { Image(systemName: "gearshape") }
                .menuIndicator(.hidden).fixedSize()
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
            Text(side == .british ? "GB" : "DE").font(Palette.title(11)).foregroundStyle(Palette.side(side))
            ForEach(0..<vm.state.rules.medalsToWin, id: \.self) { i in
                Image(systemName: i < vm.state.medalCount(side) ? "medal.fill" : "medal")
                    .foregroundStyle(i < vm.state.medalCount(side) ? Palette.accent : Palette.dim.opacity(0.5))
            }
        }
        .help("\(side.displayName): \(vm.state.medalCount(side)) of \(vm.state.rules.medalsToWin) Victory Medals")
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
                    collapsible("Unit & terrain", isOpen: $showUnit) { unitSection }
                    collapsible("Objectives", isOpen: $showObjectives) {
                        ForEach(vm.scenario.objectives, id: \.self) {
                            Text("• \($0)").font(Palette.body(12)).foregroundStyle(Palette.text)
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
                       onSelect: { vm.selectCard($0) }, onPlay: { vm.playCard($0) },
                       onDragChanged: { card, location in
                           dragCard = card
                           dragLocation = location
                           // Once the card leaves the hand for the map, light up its sectors and units.
                           if battlefieldFrame.contains(location) { vm.pickUpCard(card) }
                       },
                       onDragEnded: { card, location in
                           dragLocation = location
                           let slot = insertionSlot
                           let dropped = battlefieldFrame.contains(location) && vm.canPlayCards
                           dragCard = nil
                           if let slot {
                               vm.moveCard(card, toSlot: slot)       // reorder within the hand
                           } else if dropped {
                               vm.playCard(card)                     // play onto the battlefield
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
                Text("Deck \(vm.state.decks[vm.viewingSide]?.count ?? 0)\nDiscard \(vm.state.discards[vm.viewingSide]?.count ?? 0)")
                    .font(Palette.body(10)).foregroundStyle(Palette.dim)
                Text("Combat cards: Phase 2").font(Palette.body(9)).foregroundStyle(Palette.dim.opacity(0.7))
            }
        }
    }

    /// Always-visible actions at the foot of the sidebar.
    private var actionBar: some View {
        VStack(spacing: 6) {
            if let card = vm.selectedCard {
                Button { vm.playSelectedCard() } label: {
                    Text("Play \(card.name)").frame(maxWidth: .infinity)
                }
                .keyboardShortcut(.return, modifiers: [])
                .buttonStyle(.borderedProminent).tint(Color(red: 0.55, green: 0.44, blue: 0.20))
                .help("Play the selected card (↩). Double-click a card to play it directly.")
            }
            HStack {
                Button { vm.deselect() } label: { Text("Deselect").frame(maxWidth: .infinity) }
                    .keyboardShortcut(.escape, modifiers: [])
                Button { vm.endTurn() } label: { Text("End Turn").frame(maxWidth: .infinity) }
                    .keyboardShortcut(.return, modifiers: [.command])
                    .disabled(!vm.isHumanTurn || vm.state.phase != .act)
                    .help("End your turn and draw a card (⌘↩)")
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
                    Text(u.name).font(Palette.title(16)).foregroundStyle(Palette.side(u.side))
                    statRow("Strength", "\(u.strength) / \(def.maxStrength)")
                    statRow("Movement", "\(def.moveAllowance) hexes")
                    statRow("Range", "\(def.range) hexes")
                    statRow("Dice", def.diceByRange.map(String.init).joined(separator: " / "))
                    statRow("Orders", vm.state.ordered.contains(u.id) ? "Ordered" : "Eligible")
                    sectionTitle("Actions")
                    Text(vm.moves.isEmpty ? "No moves available" : "\(vm.moves.count) hexes reachable (green)")
                        .font(Palette.body(12)).foregroundStyle(Palette.dim)
                    ForEach(vm.attacks, id: \.self) { p in attackCard(p) }
                } else {
                    Text("No unit selected").foregroundStyle(Palette.dim).font(Palette.body(13))
                }
                if let h = vm.hoveredHex {
                    sectionTitle("Terrain")
                    let t = vm.state.map.terrain(at: h)
                    Text(t.displayName).font(Palette.title(14)).foregroundStyle(Palette.text)
                    statRow("Movement", t.rules.stopsMovement ? "Stops on entry" : "No limit")
                    statRow("Ignores (ranged)", "\(t.rules.ignoreSoldiersRanged) soldier · \(t.rules.ignoreFlagsRanged) flag")
                    statRow("Ignores (close)", "\(t.rules.ignoreSoldiersClose) soldier · \(t.rules.ignoreFlagsClose) flag")
                    statRow("Blocks sight", t.rules.blocksLOS ? "Yes" : "No")
                    if let o = vm.state.objectives.first(where: { $0.coord == h }) {
                        statRow("Objective", o.name + (o.permanent ? " (permanent)" : " (temporary)"))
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
                Text(pa.battleFury ? "Advance into the green hex and make one more close combat (Battle Fury)."
                                   : "Advance into the green hex.")
                    .font(Palette.body(12)).foregroundStyle(Palette.text)
            }
            Button("Advance") { vm.advance() }
                .keyboardShortcut("a", modifiers: [])
                .buttonStyle(.borderedProminent).tint(Color(red: 0.45, green: 0.38, blue: 0.2))
            Button("Hold") { vm.holdGround() }
                .keyboardShortcut("h", modifiers: [])
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.78)))
        .padding(.bottom, 52)
    }

    private func victoryBanner(_ w: Side) -> some View {
        VStack(spacing: 10) {
            Text("VICTORY").font(Palette.title(44)).foregroundStyle(Palette.accent)
            Text("\(w.displayName) carries the field.").font(Palette.body(16)).foregroundStyle(Palette.text)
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
                Text("PASS CONTROL").font(Palette.title(28)).foregroundStyle(Palette.accent)
                Text("\(vm.state.activeSide.displayName) to command.").font(Palette.body(16)).foregroundStyle(Palette.text)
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
