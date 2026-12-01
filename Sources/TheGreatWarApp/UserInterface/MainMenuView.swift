import SwiftUI
import AppKit
import GameCore

struct MainMenuView: View {
    var onStart: (GameViewModel) -> Void
    var onChooseBattle: () -> Void
    var onSaves: () -> Void = {}
    var onSkirmish: () -> Void = {}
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
                        if let s = GameViewModel.loadAutosave() { onStart(GameViewModel(restoring: s)) }
                    }
                    menuButton("Saved Battles and Replays") { onSaves() }
                    menuButton("Choose a Battle") { UserDefaults.standard.set(false, forKey: "select.mode"); onChooseBattle() }
                    menuButton("Local Multiplayer (Hotseat)") { UserDefaults.standard.set(true, forKey: "select.mode"); onChooseBattle() }
                    HStack(spacing: 10) {
                        menuButton("Quick Battle (Ridge 104 vs AI)") { onStart(GameViewModel(mode: .vsAI)) }
                        YearMenu(year: $quickGroundYear).frame(width: 220)
                        .help("Ground for the quick battle: green early in the war, brown and scarred later.")
                    }
                    menuButton("Skirmish") { onSkirmish() }
                    HStack(spacing: 10) {
                        Text("COMPUTER OPPONENT").font(Palette.title(13)).foregroundStyle(Palette.dim).frame(minWidth: 320, alignment: .leading)
                        DifficultyMenu().frame(width: 220)
                    }
                    menuButton("Historical Campaign", enabled: false) {}
                    menuButton("Scenario Editor", enabled: false) {}
                    menuButton("How to Play") { showHowTo = true }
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
