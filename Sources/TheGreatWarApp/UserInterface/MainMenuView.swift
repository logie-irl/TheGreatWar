import SwiftUI
import AppKit
import GameCore

struct MainMenuView: View {
    var onStart: (GameViewModel) -> Void
    @State private var showHowTo = false
    @State private var drift = false

    var body: some View {
        ZStack {
            background
            HStack {
                VStack(alignment: .leading, spacing: 10) {
                    Text("THE GREAT WAR").font(Palette.title(52)).foregroundStyle(Palette.accent)
                    Text("Western Front Tactical Command · prototype").font(Palette.body(15)).foregroundStyle(Palette.dim)
                        .padding(.bottom, 26)
                    menuButton("Continue Battle", enabled: GameViewModel.loadAutosave() != nil) {
                        if let s = GameViewModel.loadAutosave() { onStart(GameViewModel(mode: .vsAI, restoring: s)) }
                    }
                    menuButton("New Battle (vs AI)") { onStart(GameViewModel(mode: .vsAI)) }
                    menuButton("Local Multiplayer (Hotseat)") { onStart(GameViewModel(mode: .hotseat)) }
                    menuButton("Historical Campaign", enabled: false) {}
                    menuButton("Skirmish", enabled: false) {}
                    menuButton("Scenario Editor", enabled: false) {}
                    menuButton("How to Play") { showHowTo = true }
                    menuButton("Card Pictures…") { CardArt.shared.exportTemplate() }
                    menuButton("Quit") { NSApplication.shared.terminate(nil) }
                }
                .padding(50)
                Spacer()
            }
        }
        .sheet(isPresented: $showHowTo) { HowToPlayView() }
    }

    private var background: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.22, green: 0.22, blue: 0.18), Color(red: 0.06, green: 0.06, blue: 0.05)],
                           startPoint: .top, endPoint: .bottom)
            // Slowly drifting smoke banks (original, procedural).
            ForEach(0..<6, id: \.self) { i in
                Ellipse()
                    .fill(Color.white.opacity(0.05))
                    .frame(width: 520, height: 140)
                    .blur(radius: 40)
                    .offset(x: drift ? CGFloat(i * 140 - 200) : CGFloat(i * 140 - 420),
                            y: CGFloat(i * 70 - 160))
            }
            // Silhouetted horizon of shattered trees.
            GeometryReader { g in
                Path { p in
                    let h = g.size.height, w = g.size.width
                    p.move(to: CGPoint(x: 0, y: h))
                    p.addLine(to: CGPoint(x: 0, y: h * 0.8))
                    var x: CGFloat = 0
                    var i = 0
                    while x < w {
                        let peak = h * (0.78 - CGFloat((i * 37) % 11) / 200)
                        p.addLine(to: CGPoint(x: x + 30, y: peak))
                        if i % 5 == 2 {
                            p.addLine(to: CGPoint(x: x + 33, y: peak - 70))
                            p.addLine(to: CGPoint(x: x + 36, y: peak))
                        }
                        x += 60; i += 1
                    }
                    p.addLine(to: CGPoint(x: w, y: h))
                }
                .fill(Color.black.opacity(0.85))
            }
        }
        .ignoresSafeArea()
        .onAppear { withAnimation(.easeInOut(duration: 24).repeatForever(autoreverses: true)) { drift = true } }
    }

    private func menuButton(_ title: String, enabled: Bool = true, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title.uppercased()).font(Palette.title(17))
                if !enabled { Text("coming later").font(Palette.body(11)).foregroundStyle(Palette.dim) }
            }
            .foregroundStyle(enabled ? Palette.text : Palette.dim.opacity(0.6))
            .frame(minWidth: 320, alignment: .leading)
            .padding(.vertical, 6)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

struct HowToPlayView: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("HOW TO PLAY").font(Palette.title(22))
            Group {
                Text("1. Play a Command Card. It names one or more sectors and how many units you may order.")
                Text("2. Click an eligible (gold-ringed) unit in an activated sector.")
                Text("3. Click a green hex to move. Infantry move 2 hexes, or move 1 and still battle. A unit next to an enemy must close-combat it.")
                Text("4. Click a red hex to attack. Close combat rolls 3 dice; ranged fire 2 / 1 / 1 at range 2 / 3 / 4. Terrain lets defenders ignore some Soldier and Flag symbols. Hover a target for exact odds.")
                Text("5. Press End Turn (⌘↩). You draw back up to your hand size.")
                Text("Destroy enemy units to earn Victory Medals. Scroll to pan, pinch to zoom, G toggles the grid.")
            }.font(Palette.body(13))
            Text("Rules follow the published system where verified; open items are listed in RULES_IMPLEMENTATION.md.")
                .font(Palette.body(11)).foregroundStyle(.secondary)
            HStack { Spacer(); Button("Close") { dismiss() }.keyboardShortcut(.defaultAction) }
        }
        .padding(24)
        .frame(width: 520)
    }
}
