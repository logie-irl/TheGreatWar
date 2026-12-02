import SwiftUI
import GameCore

/// The campaign screen: the campaigns on the left, and for the chosen one a map of its sectors.
/// Pick a sector on the front and fight for it. A win takes it; a loss brings a counter-attack
/// that pushes the front back. Reach the far side of the map to win the campaign.
struct CampaignView: View {
    var onStart: (GameViewModel) -> Void
    var onBack: () -> Void

    @State private var campaigns: [Campaign] = []
    @State private var progress: [String: CampaignProgress] = [:]
    @State private var selected: String?
    @State private var target: Int?
    @State private var playGerman = false
    @State private var confirmRestart = false
    @AppStorage("campaign.selected") private var remembered = ""
    @AppStorage("campaign.carryOver") private var carryOver = true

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
        .onChange(of: selected) { _, new in remembered = new ?? ""; target = nil }
        .confirmationDialog("Start this campaign again? Its progress will be cleared.", isPresented: $confirmRestart) {
            Button("Start again", role: .destructive) {
                if let name = selected { CampaignStore.set(nil, for: name); progress[name] = nil; target = nil }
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
        return "\(p.held.count) of \(c.sectors.count) sectors held · \(p.victories) won, \(p.defeats) lost"
    }

    // MARK: The chosen campaign

    private func detail(_ c: Campaign) -> some View {
        let saved = progress[c.name]
        let p = saved ?? CampaignProgress(name: c.name, side: playGerman ? .german : .british, length: c.sectors.count)
        let open = p.targets
        let aim = target.flatMap { open.contains($0) ? $0 : nil } ?? open.first
        let bonus = aim.map { carryOver ? p.hqBonus(for: $0) : 0 } ?? 0
        return VStack(alignment: .leading, spacing: 12) {
            Text(c.blurb + " Attack any sector on the start line or beside one you hold; reach the far side to win.")
                .font(Palette.body(13)).foregroundStyle(Palette.dim).fixedSize(horizontal: false, vertical: true)
            CampaignMap(campaign: c, progress: p, selected: aim) { target = $0 }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.6)))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Palette.accent.opacity(0.3), lineWidth: 1))
            if let last = saved?.results.last, last.sector < c.sectors.count {
                Text(report(c, last, won: p.isWon)).font(Palette.body(13)).foregroundStyle(Palette.text)
            }
            HStack(spacing: 12) {
                if saved == nil {
                    Text("COMMAND").font(Palette.title(11)).tracking(2).foregroundStyle(Palette.dim)
                    sideChip(c.nation(of: .british), selected: !playGerman) { playGerman = false }
                    sideChip(c.nation(of: .german), selected: playGerman) { playGerman = true }
                } else {
                    Button("Start again") { confirmRestart = true }
                    Text("Medals \(p.medalsFor) for, \(p.medalsAgainst) against").font(Palette.body(12)).foregroundStyle(Palette.dim)
                }
                DifficultyMenu().frame(width: 200)
                HouseCardsToggle()
                Toggle("Carry-over", isOn: $carryOver)
                    .toggleStyle(.switch).tint(Self.brass).font(Palette.body(12)).foregroundStyle(Palette.text)
                    .help("Extra HQ tokens for the attacker: 2 when the last battle was won, and 1 for each held sector beside the target after the first. Never more than 4.")
                Spacer()
                if let aim {
                    VStack(alignment: .trailing, spacing: 4) {
                        Button { begin(c, progress: p, sector: aim) } label: {
                            Text("ATTACK: \(Campaign.shortName(c.sectors[aim]).uppercased())")
                                .font(Palette.title(15)).tracking(1.5).foregroundStyle(Palette.text).lineLimit(1)
                                .padding(.horizontal, 24).padding(.vertical, 10)
                                .background(RoundedRectangle(cornerRadius: 10).fill(Self.brass))
                                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Palette.accent, lineWidth: 1.5))
                        }
                        .buttonStyle(.plain)
                        .keyboardShortcut(.defaultAction)
                        if bonus > 0 {
                            Text("You start with \(bonus) extra HQ token\(bonus == 1 ? "" : "s")").font(Palette.body(11)).foregroundStyle(Palette.accent)
                        }
                    }
                } else if p.isWon {
                    Text("CAMPAIGN WON · \(p.verdict.uppercased())").font(Palette.title(15)).tracking(1.5).foregroundStyle(Palette.accent)
                }
            }
        }
    }

    private func report(_ c: Campaign, _ r: CampaignProgress.BattleResult, won: Bool) -> String {
        let place = Campaign.shortName(c.sectors[r.sector])
        let score = "\(r.medalsFor) medals to \(r.medalsAgainst)"
        if r.won {
            return won ? "\(place) is taken, \(score). The line is broken and the campaign is won." : "\(place) is taken, \(score). The front moves forward."
        }
        if let lost = r.lost, lost < c.sectors.count {
            return "Beaten at \(place), \(score). The counter-attack retakes \(Campaign.shortName(c.sectors[lost])) and the front falls back."
        }
        return "Beaten at \(place), \(score). The line stands where it was."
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

    private func begin(_ c: Campaign, progress p: CampaignProgress, sector: Int) {
        if progress[c.name] == nil {
            CampaignStore.set(p, for: c.name)
            progress[c.name] = p
        }
        let vm = GameViewModel(mode: .vsAI, scenario: c.battle(for: sector, progress: p, carryOver: carryOver), humanSide: p.side)
        vm.campaign = CampaignLink(name: c.name, sector: sector)
        onStart(vm)
    }
}

/// The map: one territory for each sector, in lanes running from the start line on the left to the
/// final objectives on the right. Held ground carries the player's colours, the rest the enemy's.
/// Sectors open to attack are outlined in brass; click one to choose it.
struct CampaignMap: View {
    let campaign: Campaign
    let progress: CampaignProgress
    let selected: Int?
    var onSelect: (Int) -> Void = { _ in }

    private var seed: UInt64 { campaign.name.unicodeScalars.reduce(UInt64(7)) { $0 &* 31 &+ UInt64($1.value) } }

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation(minimumInterval: 1.0 / 20)) { timeline in
                Canvas { ctx, size in
                    draw(&ctx, size, time: timeline.date.timeIntervalSinceReferenceDate)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { point in
                let shapes = Self.territories(count: progress.length, rows: progress.rows, in: geo.size, seed: seed)
                if let k = shapes.firstIndex(where: { Self.contains($0, point) }), progress.canAttack(k) { onSelect(k) }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(summary)
        .accessibilityAdjustableAction { direction in
            let open = progress.targets
            guard !open.isEmpty else { return }
            let at = selected.flatMap { open.firstIndex(of: $0) } ?? 0
            onSelect(open[(at + (direction == .increment ? 1 : open.count - 1)) % open.count])
        }
    }

    private var summary: String {
        if progress.isWon { return "Campaign map. The campaign is won." }
        let open = progress.targets.map { Campaign.shortName(campaign.sectors[$0]) }.joined(separator: ", ")
        let aim = selected.map { ". Chosen: " + Campaign.shortName(campaign.sectors[$0]) } ?? ""
        return "Campaign map. \(progress.held.count) of \(progress.length) sectors held. Open to attack: \(open)\(aim)."
    }

    private static func colour(_ nation: Nation) -> Color {
        switch nation.parent {
        case .french: return Palette.french
        case .german: return Palette.german
        default: return Palette.british
        }
    }

    /// The territories, as polygons that share their jagged borders: sector k lies in column
    /// k / rows (left to right) and lane k % rows (top to bottom).
    static func territories(count: Int, rows: Int, in size: CGSize, seed: UInt64) -> [[CGPoint]] {
        let rows = max(1, rows)
        let cols = max(1, (count + rows - 1) / rows)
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
            let i = (k / rows) * 2, j = (k % rows) * 2
            return [lattice[j][i], lattice[j][i + 1], lattice[j][i + 2], lattice[j + 1][i + 2],
                    lattice[j + 2][i + 2], lattice[j + 2][i + 1], lattice[j + 2][i], lattice[j + 1][i]]
        }
    }

    /// Whether a point lies inside a polygon (crossing count).
    static func contains(_ polygon: [CGPoint], _ p: CGPoint) -> Bool {
        var inside = false
        var j = polygon.count - 1
        for i in polygon.indices {
            let a = polygon[i], b = polygon[j]
            if (a.y > p.y) != (b.y > p.y), p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x { inside.toggle() }
            j = i
        }
        return inside
    }

    private func draw(_ ctx: inout GraphicsContext, _ size: CGSize, time: Double) {
        let count = progress.length
        let shapes = Self.territories(count: count, rows: progress.rows, in: size, seed: seed)
        let side = progress.side
        let mine = Self.colour(campaign.nation(of: side)), theirs = Self.colour(campaign.nation(of: side.opponent))
        let pulse = 0.5 + 0.5 * sin(time * 2.6)
        let red = Color(red: 0.85, green: 0.22, blue: 0.16)

        for (k, points) in shapes.enumerated() where k < campaign.sectors.count {
            var path = Path()
            path.addLines(points)
            path.closeSubpath()
            let held = progress.holds(k), open = progress.canAttack(k), chosen = k == selected
            let goal = progress.column(of: k) == progress.columns - 1
            let fill: Color = held ? mine.opacity(0.55) : (chosen ? Palette.accent.opacity(0.24 + 0.16 * pulse) : theirs.opacity(open ? 0.42 : 0.26))
            ctx.fill(path, with: .color(fill))
            ctx.stroke(path, with: .color(Color.black.opacity(0.75)), lineWidth: 2)
            if chosen {
                ctx.stroke(path, with: .color(red.opacity(0.65 + 0.35 * pulse)), style: StrokeStyle(lineWidth: 3.5, lineJoin: .round, dash: [9, 5]))
            } else if open {
                ctx.stroke(path, with: .color(Palette.accent.opacity(0.75)), style: StrokeStyle(lineWidth: 2, lineJoin: .round))
            }
            let cx = points.map(\.x).reduce(0, +) / CGFloat(points.count), cy = points.map(\.y).reduce(0, +) / CGFloat(points.count)
            let width = (points.map(\.x).max() ?? 0) - (points.map(\.x).min() ?? 0)
            // Whose flag flies here.
            let holder = campaign.nation(of: held ? side : side.opponent)
            let flagWidth: CGFloat = holder == .german ? 15 : 26, flagHeight: CGFloat = holder == .german ? 15 : 13
            ctx.opacity = held ? 1 : (open ? 0.8 : 0.5)
            ctx.draw(Image(nsImage: Emblems.emblem(holder)).interpolation(.high),
                     in: CGRect(x: cx - flagWidth / 2, y: cy - 36, width: flagWidth, height: flagHeight))
            ctx.opacity = 1
            let tag = chosen ? "ATTACK HERE" : (goal && !held ? "OBJECTIVE" : "\(k + 1)")
            ctx.draw(Text(tag).font(Palette.title(10)).tracking(chosen || goal ? 1.5 : 0)
                .foregroundStyle(chosen ? Color(red: 0.95, green: 0.45, blue: 0.35) : (goal && !held ? Palette.accent : Palette.dim)),
                     at: CGPoint(x: cx, y: cy - 11))
            let label = ctx.resolve(Text(Campaign.shortName(campaign.sectors[k])).font(Palette.title(count > 12 ? 11 : 13))
                .foregroundStyle(held || open ? Palette.text : Palette.dim))
            let box = CGSize(width: max(40, width - 22), height: 44)
            let measured = label.measure(in: box)
            ctx.draw(label, in: CGRect(x: cx - measured.width / 2, y: cy, width: measured.width, height: measured.height))
            // What has happened here so far.
            let fought = progress.results.filter { $0.sector == k }
            if !fought.isEmpty {
                let wins = fought.filter(\.won).count, losses = fought.count - wins
                ctx.draw(Text("won \(wins) · lost \(losses)").font(Palette.body(10)).foregroundStyle(Palette.dim),
                         at: CGPoint(x: cx, y: cy + measured.height + 10))
            }
        }
    }
}
