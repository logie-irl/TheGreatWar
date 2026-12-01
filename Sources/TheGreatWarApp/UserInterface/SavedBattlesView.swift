import SwiftUI
import GameCore

/// The player's saved battles: carry one on, watch it again from the first move, or delete it.
struct SavedBattlesView: View {
    var onStart: (GameViewModel) -> Void
    var onBack: () -> Void
    @State private var saves: [(url: URL, file: SaveFile)] = []

    var body: some View {
        ZStack {
            Color(red: 0.07, green: 0.08, blue: 0.07).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("SAVED BATTLES").font(Palette.title(30)).tracking(3).foregroundStyle(Palette.accent)
                    Spacer()
                    Button("Back") { onBack() }.keyboardShortcut(.cancelAction)
                }
                Text("Save a battle from the gear menu while you play. Each save also holds the whole battle so far, so it can be watched again.")
                    .font(Palette.body(13)).foregroundStyle(Palette.dim)
                if saves.isEmpty {
                    Spacer()
                    Text("No saved battles yet.").font(Palette.body(16)).foregroundStyle(Palette.dim).frame(maxWidth: .infinity)
                    Spacer()
                } else {
                    ScrollView {
                        VStack(spacing: 8) {
                            ForEach(saves, id: \.url) { entry in row(entry.url, entry.file) }
                        }
                    }
                }
            }
            .padding(40)
            .frame(maxWidth: 980)
        }
        .onAppear { saves = SaveStore.list() }
    }

    private func row(_ url: URL, _ file: SaveFile) -> some View {
        let s = file.state
        var progress = "Turn \(s.turn)"
        if let w = s.winner { progress = "Won by the " + s.nation(of: w).displayName }
        let medals = "\(s.sideName(.british)) \(s.medalCount(.british)) · \(s.sideName(.german)) \(s.medalCount(.german)) medals"
        let how = file.hotseat ? "Two players" : "You command the \(s.sideName(file.humanSide)) · \((file.difficulty ?? .commander).displayName)"
        return HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text(file.scenario.name).font(Palette.title(16)).foregroundStyle(Palette.text)
                Text(progress + " · " + medals).font(Palette.body(12)).foregroundStyle(Palette.dim)
                Text("\(how) · saved \(file.savedAt.formatted(date: .abbreviated, time: .shortened))")
                    .font(Palette.body(11)).foregroundStyle(Palette.dim)
            }
            Spacer()
            Button("Continue") { onStart(GameViewModel(restoring: file)) }
                .buttonStyle(.borderedProminent).tint(Color(red: 0.45, green: 0.38, blue: 0.2))
                .disabled(s.winner != nil)
            Button("Watch replay") { onStart(GameViewModel(replaying: file)) }
                .disabled(s.history.isEmpty)
            Button(role: .destructive) {
                SaveStore.delete(url)
                saves = SaveStore.list()
            } label: { Image(systemName: "trash") }
                .help("Delete this save")
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.black.opacity(0.45)))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Palette.accent.opacity(0.25), lineWidth: 1))
    }
}

/// The level of the computer opponent, in the game's own menu style. Stored for every new battle.
struct DifficultyMenu: View {
    @AppStorage("ai.difficulty") private var raw = AIDifficulty.commander.rawValue
    private var level: AIDifficulty { AIDifficulty(rawValue: raw) ?? .commander }

    var body: some View {
        Menu {
            ForEach(AIDifficulty.allCases, id: \.self) { d in
                Button { raw = d.rawValue } label: {
                    if d == level { Label(d.displayName, systemImage: "checkmark") } else { Text(d.displayName) }
                }
            }
        } label: {
            HStack(spacing: 8) {
                Text("Opponent: \(level.displayName)").font(Palette.body(13)).foregroundStyle(Palette.text).lineLimit(1)
                Spacer(minLength: 4)
                Image(systemName: "chevron.down").font(.system(size: 10, weight: .bold)).foregroundStyle(Palette.accent)
            }
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 6).fill(Color.black.opacity(0.55)))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Palette.accent.opacity(0.6), lineWidth: 1))
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .help(level.summary)
        .accessibilityLabel("Computer opponent: \(level.displayName)")
    }
}

/// Set up a generated battle.
struct SkirmishView: View {
    var onStart: (GameViewModel) -> Void
    var onBack: () -> Void
    @State private var options = SkirmishOptions()
    @State private var seed = UInt64.random(in: 1...999_999)
    @State private var playGerman = false
    @State private var hotseat = false

    private var scenario: ScenarioDefinition { Skirmish.make(options, seed: seed) }

    var body: some View {
        ZStack {
            Color(red: 0.07, green: 0.08, blue: 0.07).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text("SKIRMISH").font(Palette.title(30)).tracking(3).foregroundStyle(Palette.accent)
                    Spacer()
                    Button("Back") { onBack() }.keyboardShortcut(.cancelAction)
                }
                Text("A battlefield drawn up for the occasion. Choose the ground and the armies; the game lays out the rest.")
                    .font(Palette.body(13)).foregroundStyle(Palette.dim)
                Form {
                    Picker("Year", selection: $options.year) {
                        ForEach(1914...1918, id: \.self) { Text(String($0)).tag($0) }
                    }
                    Picker("Ground", selection: $options.ground) {
                        ForEach(SkirmishOptions.Ground.allCases, id: \.self) { Text($0.displayName).tag($0) }
                    }
                    Picker("Size", selection: $options.size) {
                        ForEach(SkirmishOptions.Size.allCases, id: \.self) { size in
                            Text(size.displayName + " (" + String(size.units) + " units a side)").tag(size)
                        }
                    }
                    Picker("Against the Germans", selection: $options.french) {
                        Text("British Army").tag(false)
                        Text("French Army").tag(true)
                    }
                    Toggle("Tanks and field guns (from 1916)", isOn: $options.tanks)
                    Picker("Players", selection: $hotseat) {
                        Text("Against the computer").tag(false)
                        Text("Two players, one Mac").tag(true)
                    }
                    if !hotseat {
                        Picker("You command", selection: $playGerman) {
                            Text(options.french ? "The French" : "The British").tag(false)
                            Text("The Germans").tag(true)
                        }
                        LabeledContent("Computer") { DifficultyMenu().frame(width: 240) }
                    }
                }
                .formStyle(.grouped)
                .scrollContentBackground(.hidden)
                .frame(maxWidth: 560)
                HStack(spacing: 12) {
                    Button("Different ground") { seed = UInt64.random(in: 1...999_999) }
                        .help("Lay the same kind of battlefield out afresh")
                    Text("Battlefield no. \(seed)").font(Palette.body(12)).foregroundStyle(Palette.dim)
                    Spacer()
                    Button("Begin") {
                        onStart(GameViewModel(mode: hotseat ? .hotseat : .vsAI, scenario: scenario,
                                              humanSide: playGerman && !hotseat ? .german : .british))
                    }
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent).tint(Color(red: 0.45, green: 0.38, blue: 0.2))
                }
                .frame(maxWidth: 560)
                Spacer()
            }
            .padding(40)
            .frame(maxWidth: 980, alignment: .leading)
        }
    }
}
