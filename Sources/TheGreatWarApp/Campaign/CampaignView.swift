import SwiftUI
import GameCore

/// The campaign screen: the campaigns on the left, and for the chosen one a map of its sectors
/// with the front line on it. Win the battle at the front and the line moves forward; lose it and
/// the line falls back a sector.
struct CampaignView: View {
    var onStart: (GameViewModel) -> Void
    var onBack: () -> Void

    @State private var campaigns: [Campaign] = []
    @State private var progress: [String: CampaignProgress] = [:]
    @State private var selected: String?
    @State private var playGerman = false
    @State private var confirmRestart = false
    @AppStorage("campaign.selected") private var remembered = ""

    private static let brass = Color(red: 0.45, green: 0.38, blue: 0.2)
    private var campaign: Campaign? { campaigns.first { $0.name == selected } }

    var body: some View {
        ZStack {
            MenuBackdrop().ignoresSafeArea()
            Color.black.opacity(0.66).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("HISTORICAL CAMPAIGN").font(Palette.title(32)).tracking(4).foregroundStyle(Palette.accent)
                    Spacer()
                    Button("Back") { onBack() }.keyboardShortcut(.cancelAction)
                }
                HStack(alignment: .top, spacing: 22) {
                    list.frame(width: 330)
                    if let campaign { detail(campaign) } else { Spacer() }
                }
            }
            .padding(36)
            .frame(maxWidth: 1320)
        }
        .onAppear {
            campaigns = CampaignCatalogue.all()
            progress = CampaignStore.all()
            selected = campaigns.contains { $0.name == remembered } ? remembered : campaigns.first?.name
        }
        .onChange(of: selected) { _, new in remembered = new ?? "" }
        .confirmationDialog("Start this campaign again? Its progress will be cleared.", isPresented: $confirmRestart) {
            Button("Start again", role: .destructive) {
                if let name = selected { CampaignStore.set(nil, for: name); progress[name] = nil }
            }
        }
    }

    // MARK: The campaigns

    private var list: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(campaigns) { c in
                    let p = progress[c.name]
                    Button { selected = c.name } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 8) {
                                SideEmblem(side: .british, height: 11, nation: c.nation(of: .british))
                                Text(c.name).font(Palette.title(14)).foregroundStyle(Palette.text).multilineTextAlignment(.leading)
                            }
                            Text(status(c, p)).font(Palette.body(11)).foregroundStyle(Palette.dim)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.black.opacity(selected == c.name ? 0.75 : 0.4)))
                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(selected == c.name ? Palette.accent : Palette.accent.opacity(0.2),
                                                                                lineWidth: selected == c.name ? 2 : 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected == c.name ? .isSelected : [])
                }
            }
        }
    }

    private func status(_ c: Campaign, _ p: CampaignProgress?) -> String {
        guard let p else { return "\(c.sectors.count) sectors · not begun" }
        if p.isWon { return "Won in \(p.battlesFought) battles · \(p.verdict)" }
        return "Sector \(p.front + 1) of \(c.sectors.count) · \(p.victories) won, \(p.defeats) lost"
    }

    // MARK: The chosen campaign

    private func detail(_ c: Campaign) -> some View {
        let p = progress[c.name]
        let side = p?.side ?? (playGerman ? .german : .british)
        let front = p?.front ?? 0
        return VStack(alignment: .leading, spacing: 12) {
            Text(c.blurb).font(Palette.body(13)).foregroundStyle(Palette.dim)
            CampaignMap(campaign: c, front: front, side: side, results: p?.results ?? [])
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.6)))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Palette.accent.opacity(0.3), lineWidth: 1))
            if let last = p?.results.last, last.sector < c.sectors.count {
                Text(report(c, last, front: front)).font(Palette.body(13)).foregroundStyle(Palette.text)
            }
            HStack(spacing: 12) {
                if p == nil {
                    Text("COMMAND").font(Palette.title(11)).tracking(2).foregroundStyle(Palette.dim)
                    sideChip(c.nation(of: .british), selected: !playGerman) { playGerman = false }
                    sideChip(c.nation(of: .german), selected: playGerman) { playGerman = true }
                } else {
                    Button("Start again") { confirmRestart = true }
                    if let p { Text("Medals \(p.medalsFor) for, \(p.medalsAgainst) against").font(Palette.body(12)).foregroundStyle(Palette.dim) }
                }
                DifficultyMenu().frame(width: 220)
                Spacer()
                if front < c.sectors.count {
                    Button { begin(c, side: side, sector: front) } label: {
                        Text("FIGHT: \(Campaign.shortName(c.sectors[front]).uppercased())")
                            .font(Palette.title(15)).tracking(1.5).foregroundStyle(Palette.text).lineLimit(1)
                            .padding(.horizontal, 24).padding(.vertical, 10)
                            .background(RoundedRectangle(cornerRadius: 10).fill(Self.brass))
                            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Palette.accent, lineWidth: 1.5))
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut(.defaultAction)
                } else if let p {
                    Text("CAMPAIGN WON · \(p.verdict.uppercased())").font(Palette.title(15)).tracking(1.5).foregroundStyle(Palette.accent)
                }
            }
        }
    }

    private func report(_ c: Campaign, _ r: CampaignProgress.BattleResult, front: Int) -> String {
        let place = Campaign.shortName(c.sectors[r.sector])
        if r.won {
            return front >= c.sectors.count ? "\(place) is taken, \(r.medalsFor) medals to \(r.medalsAgainst). The campaign is won."
                                            : "\(place) is taken, \(r.medalsFor) medals to \(r.medalsAgainst). The front moves forward."
        }
        return r.sector == 0 ? "\(place) held out, \(r.medalsFor) medals to \(r.medalsAgainst). The line stands where it began."
                             : "Beaten at \(place), \(r.medalsFor) medals to \(r.medalsAgainst). The front falls back to \(Campaign.shortName(c.sectors[front]))."
    }

    private func sideChip(_ nation: Nation, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                SideEmblem(side: nation == .german ? .german : .british, height: 13, nation: nation)
                Text(nation.adjective).font(Palette.body(13)).foregroundStyle(selected ? Palette.text : Palette.dim)
            }
            .padding(.horizontal, 12).frame(height: 34)
            .background(RoundedRectangle(cornerRadius: 7).fill(Color.black.opacity(selected ? 0.75 : 0.35)))
            .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(selected ? Palette.accent : Palette.accent.opacity(0.2), lineWidth: selected ? 2 : 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Command the " + nation.displayName)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func begin(_ c: Campaign, side: Side, sector: Int) {
        if progress[c.name] == nil {
            let fresh = CampaignProgress(name: c.name, side: side, length: c.sectors.count)
            CampaignStore.set(fresh, for: c.name)
            progress[c.name] = fresh
        }
        let vm = GameViewModel(mode: .vsAI, scenario: c.sectors[sector], humanSide: side)
        vm.campaign = CampaignLink(name: c.name, sector: sector)
        onStart(vm)
    }
}

/// The map: one territory for each sector, laid out in a winding line. Ground behind the front
/// carries the player's colours, ground ahead the enemy's, and the sector being fought for glows.
struct CampaignMap: View {
    let campaign: Campaign
    let front: Int
    let side: Side
    let results: [CampaignProgress.BattleResult]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20)) { timeline in
            Canvas { ctx, size in
                draw(&ctx, size, time: timeline.date.timeIntervalSinceReferenceDate)
            }
        }
        .accessibilityLabel(front < campaign.sectors.count
            ? "Campaign map. The front is at sector \(front + 1) of \(campaign.sectors.count), \(Campaign.shortName(campaign.sectors[front]))."
            : "Campaign map. Every sector is taken.")
    }

    private static func colour(_ nation: Nation) -> Color {
        switch nation.parent {
        case .french: return Palette.french
        case .german: return Palette.german
        default: return Palette.british
        }
    }

    /// The territories, as polygons that share their jagged borders. Laid out boustrophedon so each
    /// sector touches the next.
    static func territories(count: Int, in size: CGSize, seed: UInt64) -> [[CGPoint]] {
        let rows = max(1, Int((Double(count) / 6).rounded(.up)))
        let cols = max(1, Int((Double(count) / Double(rows)).rounded(.up)))
        let inset: CGFloat = 18
        let w = (size.width - inset * 2) / CGFloat(cols), h = (size.height - inset * 2) / CGFloat(rows)
        var state = seed &* 6364136223846793005 &+ 1442695040888963407
        func noise() -> CGFloat {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return CGFloat((state >> 33) % 2001) / 1000 - 1      // -1...1
        }
        // A lattice at half-cell steps; inner points are pushed about, the rim stays straight.
        var lattice: [[CGPoint]] = []
        for j in 0...(rows * 2) {
            var line: [CGPoint] = []
            for i in 0...(cols * 2) {
                let edgeX = i == 0 || i == cols * 2, edgeY = j == 0 || j == rows * 2
                let dx = edgeX ? 0 : noise() * w * 0.13, dy = edgeY ? 0 : noise() * h * 0.13
                line.append(CGPoint(x: inset + CGFloat(i) * w / 2 + dx, y: inset + CGFloat(j) * h / 2 + dy))
            }
            lattice.append(line)
        }
        return (0..<count).map { k in
            let row = k / cols
            let col = row % 2 == 0 ? k % cols : cols - 1 - k % cols
            let i = col * 2, j = row * 2
            return [lattice[j][i], lattice[j][i + 1], lattice[j][i + 2], lattice[j + 1][i + 2],
                    lattice[j + 2][i + 2], lattice[j + 2][i + 1], lattice[j + 2][i], lattice[j + 1][i]]
        }
    }

    private func draw(_ ctx: inout GraphicsContext, _ size: CGSize, time: Double) {
        let count = campaign.sectors.count
        let seed = campaign.name.unicodeScalars.reduce(UInt64(7)) { $0 &* 31 &+ UInt64($1.value) }
        let shapes = Self.territories(count: count, in: size, seed: seed)
        let mine = Self.colour(campaign.nation(of: side)), theirs = Self.colour(campaign.nation(of: side.opponent))
        let pulse = 0.5 + 0.5 * sin(time * 2.6)

        for (k, points) in shapes.enumerated() {
            var path = Path()
            path.addLines(points)
            path.closeSubpath()
            let held = k < front, contested = k == front
            let fill: Color = held ? mine.opacity(0.55) : (contested ? Palette.accent.opacity(0.22 + 0.16 * pulse) : theirs.opacity(0.30))
            ctx.fill(path, with: .color(fill))
            ctx.stroke(path, with: .color(Color.black.opacity(0.75)), lineWidth: 2)
            if contested {
                ctx.stroke(path, with: .color(Color(red: 0.85, green: 0.22, blue: 0.16).opacity(0.65 + 0.35 * pulse)),
                           style: StrokeStyle(lineWidth: 3.5, lineJoin: .round, dash: [9, 5]))
            }
            let cx = points.map(\.x).reduce(0, +) / CGFloat(points.count), cy = points.map(\.y).reduce(0, +) / CGFloat(points.count)
            let width = (points.map(\.x).max() ?? 0) - (points.map(\.x).min() ?? 0)
            // Whose flag flies here.
            let holder = campaign.nation(of: held ? side : side.opponent)
            let flagHeight: CGFloat = 13, flagWidth: CGFloat = holder == .german ? 15 : 26
            if !contested {
                ctx.opacity = held ? 1 : 0.55
                ctx.draw(Image(nsImage: Emblems.emblem(holder)).interpolation(.high),
                         in: CGRect(x: cx - flagWidth / 2, y: cy - 34, width: flagWidth, height: holder == .german ? 15 : flagHeight))
                ctx.opacity = 1
            } else {
                ctx.draw(Text("THE FRONT").font(Palette.title(10)).tracking(2).foregroundStyle(Color(red: 0.95, green: 0.45, blue: 0.35)),
                         at: CGPoint(x: cx, y: cy - 28))
            }
            ctx.draw(Text("\(k + 1)").font(Palette.title(11)).foregroundStyle(Palette.dim), at: CGPoint(x: cx, y: cy - 10))
            let label = ctx.resolve(Text(Campaign.shortName(campaign.sectors[k])).font(Palette.title(count > 12 ? 11 : 13))
                .foregroundStyle(held || contested ? Palette.text : Palette.dim))
            let box = CGRect(x: cx - (width - 22) / 2, y: cy, width: max(40, width - 22), height: 44)
            let measured = label.measure(in: box.size)
            ctx.draw(label, in: CGRect(x: cx - measured.width / 2, y: box.minY, width: measured.width, height: measured.height))
            // What has happened here so far.
            let fought = results.filter { $0.sector == k }
            if !fought.isEmpty {
                let wins = fought.filter(\.won).count, losses = fought.count - wins
                ctx.draw(Text("won \(wins) · lost \(losses)").font(Palette.body(10)).foregroundStyle(Palette.dim),
                         at: CGPoint(x: cx, y: box.minY + measured.height + 10))
            }
        }
    }
}
