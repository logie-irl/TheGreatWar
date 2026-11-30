import SwiftUI
import AppKit
import SpriteKit
import GameCore

struct BattleView: View {
    @ObservedObject var vm: GameViewModel
    var onExit: () -> Void
    @State private var leftOpen = true
    @State private var rightOpen = true

    var body: some View {
        VStack(spacing: 0) {
            topBar
            HStack(spacing: 0) {
                if leftOpen { leftPanel.frame(width: 250).transition(.move(edge: .leading)) }
                ZStack(alignment: .bottom) {
                    SpriteView(scene: vm.scene, preferredFramesPerSecond: 60)
                        .accessibilityLabel("Battlefield")
                    if !vm.message.isEmpty {
                        Text(vm.message)
                            .font(Palette.body(13)).foregroundStyle(Palette.text)
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(Capsule().fill(Color.red.opacity(0.35)))
                            .padding(.bottom, 12)
                    }
                    if vm.introPlaying { bombardmentTitle }
                    if let pa = vm.advanceOffer { advancePrompt(pa) }
                    if let w = vm.state.winner { victoryBanner(w) }
                }
                if rightOpen { rightPanel.frame(width: 290).transition(.move(edge: .trailing)) }
            }
            bottomPanel
        }
        .background(Color(red: 0.07, green: 0.08, blue: 0.07))
        .overlay { if vm.handHidden { handoverCurtain } }
        .animation(.easeInOut(duration: 0.2), value: leftOpen)
        .animation(.easeInOut(duration: 0.2), value: rightOpen)
        .animation(.easeInOut(duration: 0.5), value: vm.introPlaying)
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
        ScrollView {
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
            .padding(14)
        }
        .background(Palette.panel)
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
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Phase")
            Text(vm.phaseDescription).font(Palette.title(13)).foregroundStyle(Palette.accent)
            if let c = vm.state.activeCard {
                Text("\(c.name): \(c.text)").font(Palette.body(12)).foregroundStyle(Palette.text)
            }
            Text(vm.contextHelp).font(Palette.body(12)).foregroundStyle(Palette.dim)
                .fixedSize(horizontal: false, vertical: true)
            sectionTitle("Objectives")
            ForEach(vm.scenario.objectives, id: \.self) {
                Text("• \($0)").font(Palette.body(12)).foregroundStyle(Palette.text)
            }
            if !vm.lastCombat.isEmpty {
                sectionTitle("Last combat")
                Text(vm.lastCombat).font(Palette.body(12)).foregroundStyle(Palette.text)
            }
            sectionTitle("Battle log")
            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(vm.state.log.suffix(60).reversed().enumerated()), id: \.offset) { _, line in
                        Text(line).font(Palette.body(11)).foregroundStyle(Palette.dim)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(14)
        .background(Palette.panel)
    }

    // MARK: Bottom panel

    private var bottomPanel: some View {
        HStack(alignment: .bottom, spacing: 16) {
            // Card currently in play (after it has been played this turn).
            VStack(spacing: 4) {
                Text(vm.state.activeCard == nil ? "NO CARD IN PLAY" : "IN PLAY")
                    .font(Palette.title(9)).foregroundStyle(Palette.dim)
                if let c = vm.state.activeCard {
                    CardFace(card: c).scaleEffect(0.62, anchor: .bottom)
                        .frame(width: CardFace.size.width * 0.62, height: CardFace.size.height * 0.62)
                } else {
                    RoundedRectangle(cornerRadius: 8).strokeBorder(Palette.dim.opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .frame(width: CardFace.size.width * 0.62, height: CardFace.size.height * 0.62)
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text("COMMAND CARDS · \(vm.viewingSide.displayName.uppercased())")
                    Spacer()
                    Text("Deck \(vm.state.decks[vm.viewingSide]?.count ?? 0) · Discard \(vm.state.discards[vm.viewingSide]?.count ?? 0)")
                }
                .font(Palette.title(9)).foregroundStyle(Palette.dim)
                HandView(cards: vm.visibleHand, enabled: vm.canPlayCards, selectedID: vm.selectedCardID,
                         onSelect: { vm.selectCard($0) }, onPlay: { vm.playCard($0) })
                    .frame(maxWidth: .infinity)
            }

            VStack(alignment: .trailing, spacing: 8) {
                Text("Combat cards & reserve artillery: Phase 2").font(Palette.body(10)).foregroundStyle(Palette.dim)
                if vm.aiThinking { ProgressView().controlSize(.small) }
                if let card = vm.selectedCard {
                    Button("Play \(card.name)") { vm.playSelectedCard() }
                        .keyboardShortcut(.return, modifiers: [])
                        .buttonStyle(.borderedProminent).tint(Color(red: 0.55, green: 0.44, blue: 0.20))
                        .help("Play the selected card (↩). Double-click a card to play it directly.")
                }
                HStack {
                    Button("Deselect") { vm.deselect() }
                        .keyboardShortcut(.escape, modifiers: [])
                    Button("End Turn") { vm.endTurn() }
                        .keyboardShortcut(.return, modifiers: [.command])
                        .disabled(!vm.isHumanTurn || vm.state.phase != .act)
                        .help("End your turn and draw a card (⌘↩)")
                        .buttonStyle(.borderedProminent).tint(Color(red: 0.45, green: 0.38, blue: 0.2))
                }
            }
            .frame(width: 230, alignment: .trailing)
        }
        .padding(.horizontal, 14).padding(.top, 8).padding(.bottom, 6)
        .frame(height: 196)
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
