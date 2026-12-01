import SwiftUI
import GameCore

/// After the battle: the names of every unit wiped out, both sides, rolling slowly up the screen
/// between two rows of graves. Original artwork drawn in code.
struct RollOfHonourView: View {
    let fallen: [FallenUnit]
    let winner: Side
    let battle: String
    let turns: Int
    let onDone: () -> Void
    let onExit: () -> Void

    @State private var started = Date()
    private let speed: Double = 38          // points per second
    private let lineHeight: CGFloat = 58

    private var contentHeight: CGFloat { 260 + CGFloat(max(1, fallen.count)) * lineHeight + 220 }

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation) { timeline in
                let t = timeline.date.timeIntervalSince(started)
                // The roll climbs from below the screen and stops with the closing lines in view.
                let travel = min(CGFloat(t * speed), geo.size.height + contentHeight - geo.size.height * 0.62)
                ZStack {
                    LinearGradient(colors: [Color(red: 0.03, green: 0.04, blue: 0.07), Color(red: 0.10, green: 0.09, blue: 0.08)],
                                   startPoint: .top, endPoint: .bottom)
                    HStack(spacing: 0) {
                        GraveRow(offset: travel, seed: 3).frame(width: min(210, geo.size.width * 0.2))
                        Spacer(minLength: 0)
                        GraveRow(offset: travel, seed: 11).frame(width: min(210, geo.size.width * 0.2))
                    }
                    roll
                        .frame(width: min(640, geo.size.width * 0.56))
                        .offset(y: geo.size.height / 2 + contentHeight / 2 - travel)
                    // Names fade as they reach the top and as they rise from the bottom.
                    VStack(spacing: 0) {
                        LinearGradient(colors: [Color(red: 0.03, green: 0.04, blue: 0.07), .clear], startPoint: .top, endPoint: .bottom)
                            .frame(height: 110)
                        Spacer()
                        LinearGradient(colors: [.clear, Color(red: 0.10, green: 0.09, blue: 0.08)], startPoint: .top, endPoint: .bottom)
                            .frame(height: 110)
                    }
                    .allowsHitTesting(false)
                    VStack {
                        Spacer()
                        HStack(spacing: 12) {
                            Button("Back to the field", action: onDone).buttonStyle(.bordered)
                            Button("Return to menu", action: onExit).buttonStyle(.borderedProminent)
                        }
                        .padding(.bottom, 22)
                    }
                }
            }
        }
        .clipped()
        .onAppear { started = Date() }
        .accessibilityLabel("Roll of honour: \(fallen.count) units lost")
    }

    private var roll: some View {
        VStack(spacing: 0) {
            VStack(spacing: 10) {
                Text("ROLL OF HONOUR").font(Palette.title(40)).tracking(6).foregroundStyle(Palette.accent)
                Text(battle.uppercased()).font(Palette.title(15)).tracking(3).foregroundStyle(Palette.text)
                Text("Won by the \(winner.displayName) in \(turns) turn\(turns == 1 ? "" : "s")")
                    .font(Palette.body(14)).foregroundStyle(Palette.dim)
                Rectangle().fill(Palette.accent.opacity(0.5)).frame(width: 180, height: 1).padding(.top, 8)
            }
            .frame(height: 260)

            if fallen.isEmpty {
                Text("No unit was lost on either side.")
                    .font(Palette.body(18)).foregroundStyle(Palette.text).frame(height: lineHeight)
            } else {
                ForEach(Array(fallen.enumerated()), id: \.offset) { _, f in
                    VStack(spacing: 3) {
                        Text(f.name).font(Palette.title(19)).foregroundStyle(Palette.text)
                            .lineLimit(1).minimumScaleFactor(0.6)
                        HStack(spacing: 8) {
                            SideEmblem(side: f.side, height: 10)
                            Text("\(f.kind.def.name) · fell on turn \(f.turn)")
                                .font(Palette.body(12)).foregroundStyle(Palette.dim)
                        }
                    }
                    .frame(height: lineHeight)
                }
            }

            VStack(spacing: 8) {
                Rectangle().fill(Palette.accent.opacity(0.5)).frame(width: 180, height: 1)
                Text(tally).font(Palette.body(14)).foregroundStyle(Palette.text)
                Text("At the going down of the sun and in the morning").font(Palette.body(13)).italic().foregroundStyle(Palette.dim)
            }
            .frame(height: 220)
        }
    }

    private var tally: String {
        let b = fallen.filter { $0.side == .british }.count
        let g = fallen.filter { $0.side == .german }.count
        return "British units lost: \(b)   ·   German units lost: \(g)"
    }
}

/// A column of headstones and crosses on rough grass, scrolling with the roll.
private struct GraveRow: View {
    let offset: CGFloat
    let seed: Int

    var body: some View {
        Canvas { ctx, size in
            let spacing: CGFloat = 104
            let shift = offset.truncatingRemainder(dividingBy: spacing)
            let first = Int(offset / spacing)
            var row = 0
            while CGFloat(row) * spacing - shift + 40 < size.height + spacing {
                let index = first + row                      // stable identity for each grave as it climbs
                let y = CGFloat(row) * spacing - shift + 40
                let r = Self.noise(index, seed)
                let x = size.width * (0.28 + 0.44 * r)
                let scale = 0.85 + 0.3 * Self.noise(index, seed + 5)
                // Turf mound.
                var mound = Path()
                mound.addEllipse(in: CGRect(x: x - 34 * scale, y: y - 5, width: 68 * scale, height: 16 * scale))
                ctx.fill(mound, with: .color(Color(red: 0.13, green: 0.17, blue: 0.11)))
                if Self.noise(index, seed + 9) < 0.5 {
                    Self.headstone(&ctx, x: x, base: y, scale: scale)
                } else {
                    Self.cross(&ctx, x: x, base: y, scale: scale)
                }
                row += 1
            }
        }
    }

    static func noise(_ i: Int, _ seed: Int) -> CGFloat {
        var z = UInt64(bitPattern: Int64(i &* 7919 &+ seed &* 104729)) &+ 0x9E3779B97F4A7C15
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return CGFloat((z ^ (z >> 31)) % 1000) / 1000
    }

    /// A plain round-topped stone slab.
    static func headstone(_ ctx: inout GraphicsContext, x: CGFloat, base: CGFloat, scale s: CGFloat) {
        let w = 30 * s, h = 46 * s
        var p = Path()
        p.move(to: CGPoint(x: x - w / 2, y: base))
        p.addLine(to: CGPoint(x: x - w / 2, y: base - h + w / 2))
        p.addArc(center: CGPoint(x: x, y: base - h + w / 2), radius: w / 2, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        p.addLine(to: CGPoint(x: x + w / 2, y: base))
        p.closeSubpath()
        ctx.fill(p.offsetBy(dx: 4 * s, dy: 2 * s), with: .color(.black.opacity(0.45)))
        ctx.fill(p, with: .linearGradient(Gradient(colors: [Color(white: 0.74), Color(white: 0.50)]),
                                          startPoint: CGPoint(x: x - w / 2, y: base - h), endPoint: CGPoint(x: x + w / 2, y: base)))
        ctx.stroke(p, with: .color(Color(white: 0.22)), lineWidth: 1)
        // An incised cross and two lines of lettering.
        var mark = Path()
        mark.move(to: CGPoint(x: x, y: base - h * 0.80)); mark.addLine(to: CGPoint(x: x, y: base - h * 0.52))
        mark.move(to: CGPoint(x: x - w * 0.16, y: base - h * 0.70)); mark.addLine(to: CGPoint(x: x + w * 0.16, y: base - h * 0.70))
        for k in 0..<2 {
            let ly = base - h * (0.38 - CGFloat(k) * 0.13)
            mark.move(to: CGPoint(x: x - w * 0.28, y: ly)); mark.addLine(to: CGPoint(x: x + w * 0.28, y: ly))
        }
        ctx.stroke(mark, with: .color(Color(white: 0.25).opacity(0.8)), lineWidth: 1.2 * s)
    }

    /// A rough wooden battlefield cross.
    static func cross(_ ctx: inout GraphicsContext, x: CGFloat, base: CGFloat, scale s: CGFloat) {
        let wood = Color(red: 0.36, green: 0.27, blue: 0.17)
        let upright = CGRect(x: x - 3 * s, y: base - 50 * s, width: 6 * s, height: 50 * s)
        let arm = CGRect(x: x - 15 * s, y: base - 38 * s, width: 30 * s, height: 5.5 * s)
        for r in [upright, arm] {
            ctx.fill(Path(r.offsetBy(dx: 3.5 * s, dy: 2 * s)), with: .color(.black.opacity(0.45)))
        }
        for r in [upright, arm] {
            ctx.fill(Path(r), with: .color(wood))
            ctx.stroke(Path(r), with: .color(Color(red: 0.16, green: 0.11, blue: 0.07)), lineWidth: 0.8)
        }
        // A helmet hung on the top of the cross.
        var helmet = Path()
        helmet.addEllipse(in: CGRect(x: x - 9 * s, y: base - 56 * s, width: 18 * s, height: 9 * s))
        ctx.fill(helmet, with: .color(Color(red: 0.30, green: 0.32, blue: 0.27)))
    }
}
