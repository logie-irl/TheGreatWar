import SwiftUI
import AppKit
import SpriteKit
import GameCore

struct BattleView: View {
    @ObservedObject var vm: GameViewModel
    var onExit: () -> Void
    @AppStorage("panel.left") private var leftOpen = true
    @AppStorage("panel.right") private var rightOpen = true
    @AppStorage("panel.hand.collapsed") private var handCollapsed = false
    @AppStorage("panel.phase") private var showPhase = true
    @AppStorage("panel.objectives") private var showObjectives = true
    @AppStorage("panel.lastCombat") private var showLastCombat = true
    @AppStorage("panel.log") private var showLog = false
    @State private var previewCard: CommandCard?

    var body: some View {
        VStack(spacing: 0) {
            topBar
            // The battlefield fills the whole middle; panels float over its edges and can be hidden.
            ZStack {
                SpriteView(scene: vm.scene, preferredFramesPerSecond: 60)
                    .accessibilityLabel("Battlefield")
                HStack(alignment: .top, spacing: 0) {
                    if leftOpen { floating(leftPanel).frame(width: Self.leftWidth).transition(.move(edge: .leading).combined(with: .opacity)) }
                    Spacer(minLength: 0)
                    if rightOpen { floating(rightPanel).frame(width: Self.rightWidth).transition(.move(edge: .trailing).combined(with: .opacity)) }
                }
                .padding(10)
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
                if let c = previewCard, !handCollapsed {
                    // Large read-only preview of the hovered card; ignores the mouse entirely.
                    VStack {
                        Spacer()
                        CardFace(card: c, highlighted: c.id == vm.selectedCardID)
                            .scaleEffect(1.25, anchor: .bottom)
                            .frame(width: CardFace.size.width * 1.25, height: CardFace.size.height * 1.25)
                            .padding(.bottom, 8)
                    }
                    .allowsHitTesting(false)
                    .transition(.opacity)
                }
                if vm.introPlaying { bombardmentTitle }
                if let pa = vm.advanceOffer { VStack { Spacer(); advancePrompt(pa) } }
                if let w = vm.state.winner { victoryBanner(w) }
            }
            .clipped()
            bottomPanel
        }
        .background(Color(red: 0.07, green: 0.08, blue: 0.07))
        .overlay { if vm.handHidden { handoverCurtain } }
        .animation(.easeInOut(duration: 0.2), value: leftOpen)
        .animation(.easeInOut(duration: 0.2), value: rightOpen)
        .animation(.easeInOut(duration: 0.2), value: handCollapsed)
        .animation(.easeOut(duration: 0.12), value: previewCard?.id)
        .animation(.easeInOut(duration: 0.5), value: vm.introPlaying)
        .onAppear { updateInsets() }
        .onChange(of: leftOpen) { _, _ in updateInsets() }
        .onChange(of: rightOpen) { _, _ in updateInsets() }
    }

    static let leftWidth: CGFloat = 240
    static let rightWidth: CGFloat = 270

    /// Tell the scene which edges are covered so the map is framed in the visible area.
    private func updateInsets() {
        vm.scene.setInsets(left: leftOpen ? Self.leftWidth + 10 : 0, right: rightOpen ? Self.rightWidth + 10 : 0)
    }

    private func floating<V: View>(_ content: V) -> some View {
        content
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.55)))
            .background(RoundedRectangle(cornerRadius: 10).fill(.ultraThinMaterial).opacity(0.6))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.white.opacity(0.08)))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .shadow(color: .black.opacity(0.4), radius: 8, y: 3)
    }

    // MARK: Top bar

    private var topBar: some View {
        HStack(spacing: 18) {
            Button { leftOpen.toggle() } label: { Image(systemName: "sidebar.left") }
                .keyboardShortcut("[", modifiers: .command).help("Toggle unit panel (⌘[)")
            Text(vm.state.scenarioName.uppercased()).font(Palette.title(15)).foregroundStyle(Palette.accent)
            Divider().frame(height: 18)
            Label("Turn \(vm.state.turn)", systemImage: "clock").help("Current turn")
            HStack(spacing: 6) {
                Circle().fill(Palette.side(vm.state.activeSide)).frame(width: 10, height: 10)
                Text(vm.state.activeSide.displayName)
            }.help("Active player")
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
            Button { rightOpen.toggle() } label: { Image(systemName: "sidebar.right") }
                .keyboardShortcut("]", modifiers: .command).help("Toggle log panel (⌘])")
            Button("Toggle grid") { vm.showGrid.toggle() }.keyboardShortcut("g", modifiers: [])
                .opacity(0).frame(width: 1, height: 1).accessibilityHidden(true)
        }
        .font(Palette.body(13))
        .foregroundStyle(Palette.text)
        .padding(.horizontal, 14).padding(.vertical, 9)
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

    // MARK: Left panel

    private var leftPanel: some View {
            VStack(alignment: .leading, spacing: 12) {
                sectionTitle("Unit")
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
            .padding(12)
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

    // MARK: Right panel

    private var rightPanel: some View {
            VStack(alignment: .leading, spacing: 10) {
                collapsible("Phase", isOpen: $showPhase) {
                    Text(vm.phaseDescription).font(Palette.title(13)).foregroundStyle(Palette.accent)
                    if let c = vm.state.activeCard {
                        Text("\(c.name): \(c.text)").font(Palette.body(12)).foregroundStyle(Palette.text)
                    }
                    Text(vm.contextHelp).font(Palette.body(12)).foregroundStyle(Palette.dim)
                        .fixedSize(horizontal: false, vertical: true)
                }
                collapsible("Objectives", isOpen: $showObjectives) {
                    ForEach(vm.scenario.objectives, id: \.self) {
                        Text("• \($0)").font(Palette.body(12)).foregroundStyle(Palette.text)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                if !vm.lastCombat.isEmpty {
                    collapsible("Last combat", isOpen: $showLastCombat) {
                        Text(vm.lastCombat).font(Palette.body(12)).foregroundStyle(Palette.text)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                collapsible("Battle log", isOpen: $showLog) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(Array(vm.state.log.suffix(40).reversed().enumerated()), id: \.offset) { _, line in
                                Text(line).font(Palette.body(11)).foregroundStyle(Palette.dim)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(height: 180)
                }
            }
            .padding(12)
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

    // MARK: Bottom panel

    private var bottomPanel: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Button { handCollapsed.toggle() } label: {
                    Label(handCollapsed ? "Show hand" : "Hide hand",
                          systemImage: handCollapsed ? "chevron.up" : "chevron.down")
                }
                .buttonStyle(.plain).foregroundStyle(Palette.dim)
                .keyboardShortcut("c", modifiers: [])
                .help("Show or hide your hand (C)")
                Text("COMMAND CARDS · \(vm.viewingSide.displayName.uppercased())")
                Text("Deck \(vm.state.decks[vm.viewingSide]?.count ?? 0) · Discard \(vm.state.discards[vm.viewingSide]?.count ?? 0)")
                if let c = vm.state.activeCard, handCollapsed {
                    Text("· In play: \(c.name)").foregroundStyle(Palette.accent)
                }
                Spacer()
                if vm.aiThinking { ProgressView().controlSize(.small) }
                if let card = vm.selectedCard {
                    Button("Play \(card.name)") { vm.playSelectedCard() }
                        .keyboardShortcut(.return, modifiers: [])
                        .buttonStyle(.borderedProminent).tint(Color(red: 0.55, green: 0.44, blue: 0.20))
                        .help("Play the selected card (↩). Double-click a card to play it directly.")
                }
                Button("Deselect") { vm.deselect() }
                    .keyboardShortcut(.escape, modifiers: [])
                Button("End Turn") { vm.endTurn() }
                    .keyboardShortcut(.return, modifiers: [.command])
                    .disabled(!vm.isHumanTurn || vm.state.phase != .act)
                    .help("End your turn and draw a card (⌘↩)")
                    .buttonStyle(.borderedProminent).tint(Color(red: 0.45, green: 0.38, blue: 0.2))
            }
            .font(Palette.title(9)).foregroundStyle(Palette.dim)
            .padding(.horizontal, 14).padding(.vertical, 6)

            if !handCollapsed {
                HStack(alignment: .bottom, spacing: 16) {
                    VStack(spacing: 3) {
                        Text(vm.state.activeCard == nil ? "NO CARD IN PLAY" : "IN PLAY")
                            .font(Palette.title(8)).foregroundStyle(Palette.dim)
                        if let c = vm.state.activeCard {
                            CardFace(card: c).scaleEffect(0.48, anchor: .top)
                                .frame(width: CardFace.size.width * 0.48, height: CardFace.size.height * 0.48, alignment: .top)
                        } else {
                            RoundedRectangle(cornerRadius: 6).strokeBorder(Palette.dim.opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                                .frame(width: CardFace.size.width * 0.48, height: CardFace.size.height * 0.48)
                        }
                    }
                    HandView(cards: vm.visibleHand, enabled: vm.canPlayCards, selectedID: vm.selectedCardID,
                             hovered: $previewCard,
                             onSelect: { vm.selectCard($0) }, onPlay: { vm.playCard($0) })
                        .frame(maxWidth: .infinity)
                    Text("Combat cards &\nreserve artillery:\nPhase 2").font(Palette.body(9)).foregroundStyle(Palette.dim)
                        .multilineTextAlignment(.trailing)
                }
                .padding(.horizontal, 14)
                .frame(height: HandView.panelHeight, alignment: .bottom)
                .clipped(antialiased: false)     // cards at rest never reach over the battlefield
                .transition(.move(edge: .bottom))
            }
        }
        .background(Palette.panel)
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
