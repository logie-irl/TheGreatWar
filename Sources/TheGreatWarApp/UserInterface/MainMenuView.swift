import SwiftUI
import AppKit
import GameCore

struct MainMenuView: View {
    var onStart: (GameViewModel) -> Void
    var onChooseBattle: () -> Void
    @State private var showHowTo = false
    @AppStorage("ground.year") private var quickGroundYear = 1916

    var body: some View {
        ZStack {
            background
            HStack {
                VStack(alignment: .leading, spacing: 10) {
                    Text("THE GREAT WAR").font(Palette.title(52)).foregroundStyle(Palette.accent)
                    Text("Western Front Tactical Command · version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0 dev")").font(Palette.body(15)).foregroundStyle(Palette.dim)
                        .padding(.bottom, 26)
                    menuButton("Continue Battle", enabled: GameViewModel.loadAutosave() != nil) {
                        if let s = GameViewModel.loadAutosave() { onStart(GameViewModel(mode: .vsAI, restoring: s)) }
                    }
                    menuButton("Choose a Battle") { UserDefaults.standard.set(false, forKey: "select.mode"); onChooseBattle() }
                    menuButton("Local Multiplayer (Hotseat)") { UserDefaults.standard.set(true, forKey: "select.mode"); onChooseBattle() }
                    HStack(spacing: 10) {
                        menuButton("Quick Battle (Ridge 104 vs AI)") { onStart(GameViewModel(mode: .vsAI)) }
                        Picker("", selection: $quickGroundYear) {
                            ForEach(1914...1918, id: \.self) { Text(Palette.groundLabel($0)).tag($0) }
                        }
                        .labelsHidden().frame(width: 210)
                        .help("Ground for the quick battle: green early in the war, brown and scarred later.")
                    }
                    menuButton("Historical Campaign", enabled: false) {}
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
            MenuBackdrop()
            // Darken behind the menu so the text stays legible over the animation.
            LinearGradient(colors: [Color.black.opacity(0.7), Color.black.opacity(0.25), .clear],
                           startPoint: .leading, endPoint: .trailing)
                .frame(maxWidth: .infinity)
                .allowsHitTesting(false)
        }
        .ignoresSafeArea()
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
                Text("5. Press End Turn (⌘↩): draw a combat card or take 2 HQ. Reserve artillery (⌘A) costs HQ per targeting die and fires before any unit battles.")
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
