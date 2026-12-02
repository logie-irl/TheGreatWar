import SwiftUI
import AppKit
import GameCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Needed when launched via `swift run` (no app bundle).
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

@main
struct GreatWarMain: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        WindowGroup("The Great War") {
            RootView()
                .frame(minWidth: 1180, minHeight: 760)
                .preferredColorScheme(.dark)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1440, height: 900)
    }
}

struct RootView: View {
    enum Screen { case menu, battles, saves, skirmish, campaign }
    @State private var game: GameViewModel?
    @State private var screen = Screen.menu
    @AppStorage(Palette.textScaleKey) private var textScale = 1.0

    var body: some View {
        // A change of text size redraws whatever is on screen; the battle itself is untouched.
        let _ = (Palette.textScale = CGFloat(textScale >= 0.8 && textScale <= 1.6 ? textScale : 1))
        Group { content }.id(textScale)
    }

    @ViewBuilder private var content: some View {
        if let game {
            BattleView(vm: game) {
                // A finished campaign battle moves the front; either way the player returns to the map.
                if let link = game.campaign, game.mode != .replay {
                    CampaignStore.record(link, state: game.state, humanSide: game.humanSide)
                    screen = .campaign
                }
                self.game = nil
            }
        } else {
            switch screen {
            case .menu:
                MainMenuView(onStart: { self.game = $0 }, onChooseBattle: { screen = .battles },
                             onSaves: { screen = .saves }, onSkirmish: { screen = .skirmish }, onCampaign: { screen = .campaign })
            case .battles:
                ScenarioSelectView(onStart: { screen = .menu; self.game = $0 }, onBack: { screen = .menu })
            case .saves:
                SavedBattlesView(onStart: { screen = .menu; self.game = $0 }, onBack: { screen = .menu })
            case .campaign:
                CampaignView(onStart: { self.game = $0 }, onBack: { screen = .menu })
            case .skirmish:
                SkirmishView(onStart: { screen = .menu; self.game = $0 }, onBack: { screen = .menu })
            }
        }
    }
}
