import SwiftUI
import AppKit
import GameCore

struct MainMenuView: View {
    var onStart: (GameViewModel) -> Void
    var onChooseBattle: () -> Void
    var onSaves: () -> Void = {}
    var onSkirmish: () -> Void = {}
    var onCampaign: () -> Void = {}
    var onEditor: () -> Void = {}
    @State private var showHowTo = false

    var body: some View {
        ZStack {
            background
            HStack {
                VStack(alignment: .leading, spacing: 10) {
                    Text("THE GREAT WAR").font(Palette.title(52)).foregroundStyle(Palette.accent)
                    Text("Western Front Tactical Command · version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0 dev")").font(Palette.body(15)).foregroundStyle(Palette.dim)
                        .padding(.bottom, 26)
                    menuButton("Continue Battle", enabled: GameViewModel.loadAutosave() != nil) {
                        if let s = GameViewModel.loadAutosave() { onStart(GameViewModel(restoring: s)) }
                    }
                    menuButton("Saved Battles and Replays") { onSaves() }
                    menuButton("Choose a Battle") { UserDefaults.standard.set(false, forKey: "select.mode"); onChooseBattle() }
                    menuButton("Local Multiplayer (Hotseat)") { UserDefaults.standard.set(true, forKey: "select.mode"); onChooseBattle() }
                    menuButton("Skirmish") { onSkirmish() }
                    menuButton("Historical Campaign") { onCampaign() }
                    menuButton("Scenario Editor") { onEditor() }
                    menuButton("Tutorial") {
                        let vm = GameViewModel(mode: .vsAI, scenario: Tutorial.scenario, humanSide: .british, seed: 1915, difficulty: .recruit)
                        vm.tutorialStep = 0
                        onStart(vm)
                    }
                    menuButton("How to Play") { showHowTo = true }
                    HStack(spacing: 10) {
                        Text("TEXT SIZE").font(Palette.title(13)).foregroundStyle(Palette.dim)
                        TextSizePicker().labelsHidden().pickerStyle(.menu).frame(width: 150)
                    }
                    .padding(.vertical, 4)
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
