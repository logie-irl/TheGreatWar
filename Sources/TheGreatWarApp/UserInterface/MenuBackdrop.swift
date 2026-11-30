import SwiftUI

/// Animated main-menu backdrop in black silhouette: biplanes swooping across a smoky dusk sky,
/// smoke columns rising from the battlefield, distant gun flashes on the horizon.
/// Entirely procedural (original art); honours Reduce Motion with a still frame.
struct MenuBackdrop: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let ink = Color(red: 0.02, green: 0.02, blue: 0.02)

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60, paused: reduceMotion)) { timeline in
            Canvas { ctx, size in
                let t = reduceMotion ? 7.0 : timeline.date.timeIntervalSinceReferenceDate
                draw(&ctx, size: size, t: t)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    // MARK: Scene

    private func draw(_ ctx: inout GraphicsContext, size: CGSize, t: Double) {
        // Work in Double throughout to keep the arithmetic simple for the type checker.
        let w = Double(size.width), h = Double(size.height)
        let horizon: Double = h * 0.78

        // Sky: smoky dusk fading to black at the top.
        ctx.fill(Path(CGRect(origin: .zero, size: size)),
                 with: .linearGradient(Gradient(colors: [Color(red: 0.03, green: 0.03, blue: 0.03),
                                                         Color(red: 0.13, green: 0.12, blue: 0.10),
                                                         Color(red: 0.30, green: 0.24, blue: 0.16)]),
                                       startPoint: .zero, endPoint: CGPoint(x: 0, y: horizon)))

        // Distant gun flashes lighting the horizon.
        for k in 0..<5 {
            let phase = (t * 0.17 + Double(k) * 0.379).truncatingRemainder(dividingBy: 1)
            guard phase < 0.05 else { continue }
            let strength = 1 - phase / 0.05
            let x: Double = w * (0.1 + Double((k * 47) % 80) / 100)
            let r: Double = w * 0.18
            ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: horizon - r * 0.45, width: r * 2, height: r * 0.9)),
                     with: .radialGradient(Gradient(colors: [Color(red: 1, green: 0.75, blue: 0.4).opacity(0.35 * strength), .clear]),
                                           center: CGPoint(x: x, y: horizon), startRadius: 0, endRadius: r))
        }

        // Smoke columns rising from the battlefield (drawn behind the horizon silhouette).
        ctx.drawLayer { layer in
            layer.addFilter(.blur(radius: 14))
            let plumes: [(x: Double, drift: Double, rate: Double)] = [(0.14, 0.9, 1.0), (0.37, 0.6, 0.8), (0.58, 1.1, 1.15), (0.83, 0.7, 0.9)]
            for (k, plume) in plumes.enumerated() {
                let bx: Double = w * plume.x, by: Double = horizon + 4
                let base = CGPoint(x: bx, y: by)
                // Fire glow at the root of the column, flickering.
                let flicker = 0.75 + 0.25 * sin(t * 9 + Double(k) * 2.1) * sin(t * 3.7 + Double(k))
                layer.fill(Path(ellipseIn: CGRect(x: bx - 40, y: by - 26, width: 80, height: 40)),
                           with: .radialGradient(Gradient(colors: [Color(red: 1, green: 0.45, blue: 0.12).opacity(0.45 * flicker), .clear]),
                                                 center: base, startRadius: 0, endRadius: 40))
                let count = 14
                let life = 16.0 / plume.rate
                for j in 0..<count {
                    let age = (t + Double(j) * life / Double(count) + Double(k) * 3.3).truncatingRemainder(dividingBy: life) / life
                    let rise: Double = age * h * 0.62
                    let sway: Double = sin(age * 5 + Double(k) + t * 0.3) * 14 * age
                    let spread: Double = age * age * w * 0.12 * plume.drift
                    let x: Double = bx + spread + sway
                    let y: Double = by - rise
                    let r: Double = 16 + age * 95
                    let fadeIn: Double = age < 0.08 ? age / 0.08 : 1
                    let opacity: Double = fadeIn * (1 - age) * 0.85
                    let shade: Double = 0.05 + 0.10 * (1 - age)
                    layer.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r * 0.8, width: r * 2, height: r * 1.6)),
                               with: .color(Color(red: shade * 1.05, green: shade, blue: shade * 0.9).opacity(opacity)))
                }
            }
        }

        // Biplanes swooping across the sky at different depths and directions.
        let flights: [(period: Double, offset: Double, altitude: Double, dip: Double, scale: Double, rightward: Bool)] = [
            (19, 0, 0.26, 0.10, 1.0, true),
            (27, 9, 0.16, 0.06, 0.62, false),
            (23, 15, 0.36, 0.14, 0.8, true),
            (31, 4, 0.10, 0.04, 0.45, false)
        ]
        for f in flights {
            let p = ((t + f.offset) / f.period).truncatingRemainder(dividingBy: 1)   // 0...1 across the sky
            let u = f.rightward ? p : 1 - p
            let x: Double = -0.15 * w + u * 1.3 * w
            // A swoop: dive in the middle of the pass, then climb away.
            let swoop: Double = h * f.dip * sin(p * .pi)
            let wobble: Double = h * 0.02 * sin(p * .pi * 5)
            let y: Double = h * f.altitude + swoop + wobble
            let dSwoop: Double = h * f.dip * .pi * cos(p * .pi)
            let dWobble: Double = h * 0.02 * .pi * 5 * cos(p * .pi * 5)
            let dy: Double = dSwoop + dWobble
            let dx: Double = 1.3 * w
            let angle: Double = atan2(dy, dx) * (f.rightward ? 1 : -1)
            let planeScale: Double = f.scale * min(w, 1400) / 1400 * 1.6
            biplane(&ctx, at: CGPoint(x: x, y: y), scale: planeScale,
                    angle: angle, facingRight: f.rightward, t: t)
        }

        // Foreground: shattered trees, wire pickets and a trench parapet in black silhouette.
        var ground = Path()
        ground.move(to: CGPoint(x: 0, y: h))
        ground.addLine(to: CGPoint(x: 0, y: horizon + 6))
        var x = 0.0
        var i = 0
        while x < w {
            let peak: Double = horizon + 6 - Double((i * 37) % 11) * 1.6
            ground.addLine(to: CGPoint(x: x + 30, y: peak))
            if i % 5 == 2 {          // splintered trunk
                ground.addLine(to: CGPoint(x: x + 33, y: peak - 78))
                ground.addLine(to: CGPoint(x: x + 35, y: peak - 52))
                ground.addLine(to: CGPoint(x: x + 46, y: peak - 64))
                ground.addLine(to: CGPoint(x: x + 37, y: peak - 46))
                ground.addLine(to: CGPoint(x: x + 38, y: peak))
            } else if i % 7 == 4 {   // wire picket
                ground.addLine(to: CGPoint(x: x + 31, y: peak - 22))
                ground.addLine(to: CGPoint(x: x + 33, y: peak - 22))
                ground.addLine(to: CGPoint(x: x + 33, y: peak))
            }
            x += 60; i += 1
        }
        ground.addLine(to: CGPoint(x: w, y: h))
        ground.closeSubpath()
        ctx.fill(ground, with: .color(Self.ink))
        // Coiled wire strung between pickets.
        var wire = Path()
        wire.move(to: CGPoint(x: 0, y: horizon - 4))
        var wx = 0.0
        while wx < w {
            wire.addCurve(to: CGPoint(x: wx + 12, y: horizon - 4),
                          control1: CGPoint(x: wx + 1, y: horizon - 14), control2: CGPoint(x: wx + 13, y: horizon - 14))
            wx += 9
        }
        ctx.stroke(wire, with: .color(Self.ink.opacity(0.9)), lineWidth: 1)

        // Vignette.
        ctx.fill(Path(CGRect(origin: .zero, size: size)),
                 with: .radialGradient(Gradient(colors: [.clear, Color.black.opacity(0.65)]),
                                       center: CGPoint(x: w * 0.55, y: h * 0.55), startRadius: CGFloat(min(w, h) * 0.35), endRadius: CGFloat(max(w, h) * 0.8)))
    }

    // MARK: Biplane silhouette

    private func biplane(_ ctx: inout GraphicsContext, at p: CGPoint, scale s: Double, angle: Double, facingRight: Bool, t: Double) {
        var g = ctx
        g.translateBy(x: p.x, y: p.y)
        g.rotate(by: .radians(angle))
        g.scaleBy(x: facingRight ? s : -s, y: s)

        var body = Path()
        // Fuselage: blunt engine cowling tapering to the tail.
        body.move(to: CGPoint(x: 30, y: -3))
        body.addLine(to: CGPoint(x: 33, y: 0))
        body.addLine(to: CGPoint(x: 30, y: 4))
        body.addLine(to: CGPoint(x: 6, y: 5))
        body.addLine(to: CGPoint(x: -30, y: 2))
        body.addLine(to: CGPoint(x: -32, y: -1))
        body.addLine(to: CGPoint(x: -8, y: -4))
        body.addLine(to: CGPoint(x: 2, y: -7))     // cockpit / pilot's head
        body.addLine(to: CGPoint(x: 6, y: -4))
        body.closeSubpath()
        // Upper and lower wings (side-on, as thin slabs).
        body.addRoundedRect(in: CGRect(x: -6, y: -16, width: 26, height: 3.2), cornerSize: CGSize(width: 1.5, height: 1.5))
        body.addRoundedRect(in: CGRect(x: -3, y: 4, width: 22, height: 2.8), cornerSize: CGSize(width: 1.2, height: 1.2))
        // Tail fin and stabiliser.
        body.move(to: CGPoint(x: -26, y: -1)); body.addLine(to: CGPoint(x: -33, y: -11)); body.addLine(to: CGPoint(x: -36, y: -11))
        body.addLine(to: CGPoint(x: -34, y: 0)); body.closeSubpath()
        body.addRect(CGRect(x: -36, y: 0, width: 12, height: 2))
        // Wheels.
        body.addEllipse(in: CGRect(x: 9, y: 11, width: 6, height: 6))
        g.fill(body, with: .color(Self.ink))

        var struts = Path()
        for sx in [0.0, 14.0] { struts.move(to: CGPoint(x: sx, y: -13)); struts.addLine(to: CGPoint(x: sx + 1, y: 4)) }
        struts.move(to: CGPoint(x: 8, y: 5)); struts.addLine(to: CGPoint(x: 12, y: 12))
        struts.move(to: CGPoint(x: 18, y: 5)); struts.addLine(to: CGPoint(x: 12, y: 12))
        g.stroke(struts, with: .color(Self.ink), lineWidth: 1.2)

        // Spinning propeller: a faint disc that shimmers.
        let shimmer = 0.25 + 0.15 * sin(t * 40)
        g.fill(Path(ellipseIn: CGRect(x: 33, y: -11, width: 3, height: 22)), with: .color(Self.ink.opacity(shimmer)))
    }
}
