import SpriteKit
import GameCore

/// Board-game style battle dice rolled onto the map. Purely cosmetic: the faces shown are the
/// ones the rules engine already rolled (passed in from the `diceRolled` event).
enum DiceArt {
    static let ivory = SKColor(red: 0.94, green: 0.90, blue: 0.80, alpha: 1)
    static let edge = SKColor(red: 0.35, green: 0.30, blue: 0.22, alpha: 1)
    static let ink = SKColor(red: 0.12, green: 0.11, blue: 0.09, alpha: 1)
    static let red = SKColor(red: 0.72, green: 0.13, blue: 0.10, alpha: 1)
    static let size: CGFloat = 32

    /// Time from the throw until the dice have settled (casualties wait for this).
    static func settleTime(speed: Double) -> Double { 0.85 / speed }

    // MARK: Faces

    static func face(_ f: DieFace) -> SKNode {
        let n = SKNode()
        n.setScale(size / 22)       // icons are drawn for a 22 pt die
        switch f {
        case .soldier:   // helmeted head and shoulders
            n.addChild(SoldierArt.shape(rounded(CGRect(x: -6, y: -7, width: 12, height: 6), 2.5), ink, line: 0))
            n.addChild(SoldierArt.ellipse(CGRect(x: -3, y: -2.5, width: 6, height: 6), ink, line: 0))
            n.addChild(SoldierArt.ellipse(CGRect(x: -6, y: 1.8, width: 12, height: 4), ink, line: 0))
            n.addChild(SoldierArt.ellipse(CGRect(x: -3.4, y: 2.6, width: 6.8, height: 4.6), ink, line: 0))
        case .burst:     // explosion star
            let p = CGMutablePath()
            for i in 0..<16 {
                let a = CGFloat(i) / 16 * .pi * 2
                let r: CGFloat = i % 2 == 0 ? 8 : 3.6
                let pt = CGPoint(x: cos(a) * r, y: sin(a) * r)
                if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
            p.closeSubpath()
            n.addChild(SoldierArt.shape(p, SKColor(red: 0.85, green: 0.38, blue: 0.10, alpha: 1), line: 0.8, stroke: ink))
        case .hq:        // command star
            let p = CGMutablePath()
            for i in 0..<10 {
                let a = CGFloat(i) / 10 * .pi * 2 + .pi / 2
                let r: CGFloat = i % 2 == 0 ? 7.5 : 3.2
                let pt = CGPoint(x: cos(a) * r, y: sin(a) * r)
                if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
            p.closeSubpath()
            n.addChild(SoldierArt.shape(p, SKColor(red: 0.80, green: 0.62, blue: 0.18, alpha: 1), line: 0.8, stroke: ink))
        case .flag:      // pennant on a pole
            n.addChild(SoldierArt.stroke(CGPoint(x: -4, y: -7), CGPoint(x: -4, y: 7), ink, width: 1.4))
            let p = CGMutablePath()
            p.move(to: CGPoint(x: -3.4, y: 7))
            p.addLine(to: CGPoint(x: 6.5, y: 3.6))
            p.addLine(to: CGPoint(x: -3.4, y: 0.4))
            p.closeSubpath()
            n.addChild(SoldierArt.shape(p, SKColor(red: 0.20, green: 0.32, blue: 0.55, alpha: 1), line: 0.7, stroke: ink))
        case .deadly:    // skull
            n.addChild(SoldierArt.ellipse(CGRect(x: -6, y: -2.5, width: 12, height: 10), red, line: 0))
            n.addChild(SoldierArt.shape(rounded(CGRect(x: -3.6, y: -6.5, width: 7.2, height: 5), 1.2), red, line: 0))
            for x in [-2.6, 2.6] as [CGFloat] {
                n.addChild(SoldierArt.ellipse(CGRect(x: x - 1.6, y: 0.4, width: 3.2, height: 3.2), ivory, line: 0))
            }
            for x in [-1.8, 0, 1.8] as [CGFloat] {
                n.addChild(SoldierArt.stroke(CGPoint(x: x, y: -6.4), CGPoint(x: x, y: -4.2), ivory, width: 0.8))
            }
        }
        return n
    }

    static func rounded(_ r: CGRect, _ c: CGFloat) -> CGPath {
        CGPath(roundedRect: r, cornerWidth: c, cornerHeight: c, transform: nil)
    }

    static func makeDie() -> (die: SKNode, faceHolder: SKNode, glow: SKShapeNode) {
        let die = SKNode()
        let shadow = SKShapeNode(path: rounded(CGRect(x: -size / 2, y: -size / 2, width: size, height: size), 5))
        shadow.fillColor = SKColor(white: 0, alpha: 0.4)
        shadow.strokeColor = .clear
        shadow.position = CGPoint(x: 2.5, y: -3)
        die.addChild(shadow)
        let glow = SKShapeNode(path: rounded(CGRect(x: -size / 2 - 3, y: -size / 2 - 3, width: size + 6, height: size + 6), 7))
        glow.fillColor = .clear
        glow.strokeColor = .clear
        glow.lineWidth = 2.5
        glow.glowWidth = 4
        die.addChild(glow)
        let body = SKShapeNode(path: rounded(CGRect(x: -size / 2, y: -size / 2, width: size, height: size), 5))
        body.fillColor = ivory
        body.strokeColor = edge
        body.lineWidth = 1.2
        die.addChild(body)
        // A sliver of a second face to suggest a cube in 2.5D.
        let side = SKShapeNode(path: rounded(CGRect(x: -size / 2 + 2, y: -size / 2 - 3.5, width: size - 4, height: 4), 2))
        side.fillColor = SKColor(red: 0.78, green: 0.73, blue: 0.62, alpha: 1)
        side.strokeColor = edge
        side.lineWidth = 0.8
        side.zPosition = -0.5
        die.addChild(side)
        let holder = SKNode()
        die.addChild(holder)
        return (die, holder, glow)
    }

    // MARK: Roll

    /// Throws one die per roll from beside the attacker towards the target; they tumble,
    /// bounce, land on the rolled faces, glow by effect, then fade.
    static func roll(_ rolls: [Int], from a: CGPoint, to b: CGPoint, close: Bool, in layer: SKNode, speed: Double) {
        let faces = rolls.map(DieFace.init(roll:))
        let n = faces.count
        // Landing row: just beside the target, between it and the attacker.
        let dx = a.x - b.x, dy = a.y - b.y
        let len = max(hypot(dx, dy), 1)
        let toward = CGPoint(x: dx / len, y: dy / len)
        let perp = CGPoint(x: -toward.y, y: toward.x)
        let centre = CGPoint(x: b.x + toward.x * 50, y: b.y + toward.y * 50 + 10)
        let start = CGPoint(x: a.x + toward.x * -10, y: a.y + 18)
        let settle = settleTime(speed: speed)

        for (i, f) in faces.enumerated() {
            let (die, holder, glow) = makeDie()
            die.zPosition = 60 + CGFloat(i)
            die.position = start
            die.setScale(0.6)
            layer.addChild(die)
            let offset = (CGFloat(i) - CGFloat(n - 1) / 2) * (size + 6)
            let land = CGPoint(x: centre.x + perp.x * offset + .random(in: -3...3),
                               y: centre.y + perp.y * offset + .random(in: -3...3))

            // Tumble: random faces flicker while it flies and bounces.
            var tumble: [SKAction] = []
            let flips = 9
            for _ in 0..<flips {
                tumble.append(.run {
                    holder.removeAllChildren()
                    holder.addChild(face(DieFace(roll: Int.random(in: 1...6))))
                })
                tumble.append(.wait(forDuration: settle / Double(flips + 2)))
            }
            let fly = SKAction.move(to: land, duration: settle * 0.75)
            fly.timingMode = .easeOut
            let hop = SKAction.sequence([.moveBy(x: 0, y: 14, duration: settle * 0.12), .moveBy(x: 0, y: -14, duration: settle * 0.13)])
            hop.timingMode = .easeIn
            let spin = SKAction.rotate(byAngle: .pi * CGFloat.random(in: 3...5) * (Bool.random() ? 1 : -1), duration: settle)
            spin.timingMode = .easeOut

            let (glowColor, hit) = effect(of: f, close: close)
            die.run(.sequence([
                .wait(forDuration: Double(i) * 0.05 / speed),
                .group([.sequence([fly, hop]), spin, .scale(to: 1, duration: settle * 0.6), .sequence(tumble)]),
                .run {
                    holder.removeAllChildren()
                    holder.addChild(face(f))
                    die.zRotation = CGFloat.random(in: -0.12...0.12)
                    glow.strokeColor = glowColor
                },
                .scale(to: hit ? 1.18 : 1.06, duration: 0.08),
                .scale(to: 1, duration: 0.1),
                .wait(forDuration: 1.5 / speed),
                .fadeOut(withDuration: 0.4 / speed),
                .removeFromParent()
            ]))
        }
    }

    /// Glow colour for a landed face: red = scores a hit, amber = retreat flag, gold = HQ token,
    /// none = no effect (Deadly at range).
    static func effect(of f: DieFace, close: Bool) -> (SKColor, Bool) {
        switch f {
        case .soldier, .burst: return (SKColor(red: 0.95, green: 0.25, blue: 0.18, alpha: 0.95), true)
        case .deadly: return close ? (SKColor(red: 0.95, green: 0.25, blue: 0.18, alpha: 0.95), true) : (.clear, false)
        case .flag: return (SKColor(red: 0.98, green: 0.72, blue: 0.20, alpha: 0.95), false)
        case .hq: return (SKColor(red: 0.95, green: 0.85, blue: 0.45, alpha: 0.9), false)
        }
    }
}

/// Small, persistent blood marks where units take hits. Subtle, darkened red, never over units.
enum BloodArt {
    static func splatter(at p: CGPoint, amount: Int, in layer: SKNode) {
        let node = SKNode()
        node.position = CGPoint(x: p.x + .random(in: -16...16), y: p.y + .random(in: -12...8))
        let rng = SeededRNGBox(seed: UInt64.random(in: 1...UInt64.max))
        let base = SKColor(red: 0.42, green: 0.05, blue: 0.04, alpha: 1)
        let pools = min(1 + amount, 4)
        for _ in 0..<pools {
            let r = 2.4 + rng.unit() * 3.2
            let blob = SKShapeNode(path: Blob.path(radius: r, squash: 0.7, jag: 0.5, points: 9, rng: rng))
            blob.fillColor = base.withAlphaComponent(0.55 + rng.unit() * 0.25)
            blob.strokeColor = .clear
            blob.position = CGPoint(x: rng.spread(7), y: rng.spread(5))
            node.addChild(blob)
        }
        for _ in 0..<(3 + amount * 2) {
            let d = SKShapeNode(circleOfRadius: 0.5 + rng.unit() * 0.9)
            d.fillColor = base.withAlphaComponent(0.7)
            d.strokeColor = .clear
            let a = rng.unit() * .pi * 2, dist = 6 + rng.unit() * 9
            d.position = CGPoint(x: cos(a) * dist, y: sin(a) * dist * 0.7)
            node.addChild(d)
        }
        node.alpha = 0
        layer.addChild(node)
        node.run(.fadeIn(withDuration: 0.25))
        // Keep the battlefield readable: only the most recent marks stay.
        if layer.children.count > 90 { layer.children.first?.removeFromParent() }
    }
}
