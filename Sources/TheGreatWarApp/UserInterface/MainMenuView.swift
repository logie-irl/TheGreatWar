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
    @AppStorage(Palette.saveEnergyKey) private var saveEnergy = true
    @State private var showHowTo = false

    var body: some View {
        ZStack {
            background
            HStack {
                VStack(alignment: .leading, spacing: 10) {
                    Text("THE GREAT WAR").font(Palette.title(52)).foregroundStyle(Palette.accent)
                    Text("Western Front Tactical Command · version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0 dev")").font(Palette.body(15)).foregroundStyle(Palette.dim)
                        .padding(.bottom, 26)
                    // The ways to play, large.
                    menuButton("Continue Battle", enabled: GameViewModel.loadAutosave() != nil) {
                        if let s = GameViewModel.loadAutosave() { onStart(GameViewModel(restoring: s)) }
                    }
                    menuButton("Choose a Battle") { onChooseBattle() }
                    menuButton("Skirmish") { onSkirmish() }
                    menuButton("Historical Campaign") { onCampaign() }

                    // Everything else, small, in two columns.
                    Rectangle().fill(Palette.accent.opacity(0.35)).frame(width: 320, height: 1).padding(.vertical, 12)
                    Grid(alignment: .leading, horizontalSpacing: 34, verticalSpacing: 12) {
                        GridRow {
                            smallButton("Saved Battles") { onSaves() }
                            smallButton("Scenario Editor") { onEditor() }
                        }
                        GridRow {
                            smallButton("Tutorial") {
                                let vm = GameViewModel(mode: .vsAI, scenario: Tutorial.scenario, humanSide: .british, seed: 1915, difficulty: .recruit)
                                vm.tutorialStep = 0
                                onStart(vm)
                            }
                            smallButton("How to Play") { showHowTo = true }
                        }
                        GridRow {
                            Menu {
                                TextSizePicker().pickerStyle(.inline)
                            } label: {
                                Text("TEXT SIZE").font(Palette.title(13)).foregroundStyle(Palette.text)
                            }
                            .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                            smallButton("Quit") { NSApplication.shared.terminate(nil) }
                        }
                        GridRow {
                            Toggle("SAVE ENERGY", isOn: $saveEnergy)
                                .toggleStyle(.switch).tint(Color(red: 0.45, green: 0.38, blue: 0.2))
                                .font(Palette.title(13)).foregroundStyle(Palette.text)
                                .help("Draws the game at half the frame rate, which is much easier on the battery. Switch it off for the smoothest animation.")
                                .gridCellColumns(2)
                        }
                    }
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

    private func smallButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title.uppercased()).font(Palette.title(13)).foregroundStyle(Palette.text)
                .frame(minWidth: 130, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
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
