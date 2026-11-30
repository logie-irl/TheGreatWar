import SwiftUI
import AppKit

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
    @State private var game: GameViewModel?
    @State private var choosing = false

    var body: some View {
        if let game {
            BattleView(vm: game) { self.game = nil }
        } else if choosing {
            ScenarioSelectView(onStart: { choosing = false; self.game = $0 }, onBack: { choosing = false })
        } else {
            MainMenuView(onStart: { self.game = $0 }, onChooseBattle: { choosing = true })
        }
    }
}
