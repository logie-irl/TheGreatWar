import SpriteKit
import GameCore

/// Procedural vector decoration for terrain hexes (original art, no external assets).
enum TerrainArt {
    static func decorate(_ tile: SKShapeNode, terrain: Terrain, rng: inout SeededRNG, size: CGFloat) {
        func r(_ spread: CGFloat) -> CGFloat { CGFloat(rng.next() % 1000) / 1000 * spread * 2 - spread }

        // Ground speckle on every hex for texture.
        for _ in 0..<6 {
            let d = SKShapeNode(circleOfRadius: CGFloat(1 + rng.next() % 3))
            d.position = CGPoint(x: r(size * 0.6), y: r(size * 0.5))
            d.fillColor = SKColor(white: 0, alpha: 0.10)
            d.strokeColor = .clear
            tile.addChild(d)
        }

        switch terrain {
        case .woods:
            for _ in 0..<5 {
                let shadow = SKShapeNode(circleOfRadius: 10)
                let tree = SKShapeNode(circleOfRadius: 10 + r(2))
                let p = CGPoint(x: r(size * 0.45), y: r(size * 0.4))
                shadow.position = CGPoint(x: p.x + 4, y: p.y - 4)
                shadow.fillColor = SKColor(white: 0, alpha: 0.3); shadow.strokeColor = .clear
                tree.position = p
                tree.fillColor = SKColor(red: 0.18, green: 0.27 + r(0.04), blue: 0.13, alpha: 1)
                tree.strokeColor = SKColor(red: 0.12, green: 0.18, blue: 0.08, alpha: 1)
                tile.addChild(shadow); tile.addChild(tree)
            }
        case .hills:
            for (i, s) in [CGFloat(0.8), 0.55, 0.3].enumerated() {
                let e = SKShapeNode(ellipseOf: CGSize(width: size * 1.5 * s, height: size * 1.0 * s))
                e.position = CGPoint(x: CGFloat(i) * 2, y: CGFloat(i) * 3)
                e.fillColor = SKColor(white: 1, alpha: 0.06)
                e.strokeColor = SKColor(white: 0, alpha: 0.18)
                tile.addChild(e)
            }
        case .trench, .communicationTrench:
            let path = CGMutablePath()
            path.move(to: CGPoint(x: -size * 0.8, y: 0))
            var x = -size * 0.8
            var up = true
            while x < size * 0.8 {
                x += size * 0.25
                path.addLine(to: CGPoint(x: x, y: up ? size * 0.12 : -size * 0.12))
                up.toggle()
            }
            let t = SKShapeNode(path: path)
            t.strokeColor = SKColor(red: 0.16, green: 0.12, blue: 0.07, alpha: 1)
            t.lineWidth = terrain == .trench ? 8 : 5
            t.lineJoin = .miter
            tile.addChild(t)
            let sand = SKShapeNode(path: path)
            sand.position = CGPoint(x: 0, y: 5)
            sand.strokeColor = SKColor(red: 0.55, green: 0.5, blue: 0.38, alpha: 0.6)
            sand.lineWidth = 3
            tile.addChild(sand)
        case .wire:
            for row in [-0.2, 0.2] as [CGFloat] {
                let path = CGMutablePath()
                path.move(to: CGPoint(x: -size * 0.7, y: size * row))
                var x = -size * 0.7
                while x < size * 0.7 {
                    path.addCurve(to: CGPoint(x: x + 8, y: size * row),
                                  control1: CGPoint(x: x + 1, y: size * row + 7),
                                  control2: CGPoint(x: x + 9, y: size * row + 7))
                    x += 6
                }
                let w = SKShapeNode(path: path)
                w.strokeColor = SKColor(white: 0.2, alpha: 0.9)
                w.lineWidth = 1.2
                tile.addChild(w)
            }
        case .crater:
            for _ in 0..<2 {
                let c = SKShapeNode(ellipseOf: CGSize(width: 22 + r(4), height: 15 + r(3)))
                c.position = CGPoint(x: r(size * 0.35), y: r(size * 0.3))
                c.fillColor = SKColor(red: 0.2, green: 0.17, blue: 0.11, alpha: 1)
                c.strokeColor = SKColor(red: 0.55, green: 0.5, blue: 0.36, alpha: 0.7)
                c.lineWidth = 2
                tile.addChild(c)
            }
        case .building, .bunker, .ruins:
            let w: CGFloat = terrain == .bunker ? 34 : 30
            let shadow = SKShapeNode(rectOf: CGSize(width: w, height: 22), cornerRadius: 2)
            shadow.position = CGPoint(x: 5, y: -5)
            shadow.fillColor = SKColor(white: 0, alpha: 0.35); shadow.strokeColor = .clear
            tile.addChild(shadow)
            let b = SKShapeNode(rectOf: CGSize(width: w, height: 22), cornerRadius: terrain == .bunker ? 6 : 1)
            b.fillColor = terrain == .bunker ? SKColor(white: 0.55, alpha: 1)
                        : SKColor(red: 0.52, green: 0.38, blue: 0.30, alpha: terrain == .ruins ? 0.6 : 1)
            b.strokeColor = SKColor(white: 0.1, alpha: 0.8)
            tile.addChild(b)
            if terrain == .ruins {
                for _ in 0..<4 {
                    let rubble = SKShapeNode(rectOf: CGSize(width: 5, height: 4))
                    rubble.position = CGPoint(x: r(18), y: r(14))
                    rubble.fillColor = SKColor(white: 0.45, alpha: 1); rubble.strokeColor = .clear
                    tile.addChild(rubble)
                }
            }
        case .road:
            let road = SKShapeNode(rectOf: CGSize(width: 14, height: size * 2))
            road.fillColor = SKColor(red: 0.58, green: 0.53, blue: 0.40, alpha: 0.8)
            road.strokeColor = .clear
            tile.addChild(road)
        case .open:
            break
        }
    }
}

enum Effects {
    static func rifleVolley(from a: CGPoint, to b: CGPoint, in layer: SKNode, speed: Double) {
        for i in 0..<5 {
            let path = CGMutablePath()
            let jitter = CGPoint(x: CGFloat.random(in: -12...12), y: CGFloat.random(in: -10...10))
            path.move(to: a)
            path.addLine(to: CGPoint(x: b.x + jitter.x, y: b.y + jitter.y))
            let tracer = SKShapeNode(path: path)
            tracer.strokeColor = SKColor(red: 1, green: 0.85, blue: 0.5, alpha: 0.9)
            tracer.lineWidth = 1.5
            tracer.glowWidth = 2
            tracer.alpha = 0
            layer.addChild(tracer)
            tracer.run(.sequence([.wait(forDuration: Double(i) * 0.06 / speed),
                                  .fadeIn(withDuration: 0.02),
                                  .fadeOut(withDuration: 0.25 / speed),
                                  .removeFromParent()]))
        }
        let flash = SKShapeNode(circleOfRadius: 6)
        flash.position = a
        flash.fillColor = SKColor(red: 1, green: 0.8, blue: 0.4, alpha: 1)
        flash.strokeColor = .clear
        flash.glowWidth = 8
        layer.addChild(flash)
        flash.run(.sequence([.fadeOut(withDuration: 0.3 / speed), .removeFromParent()]))
        dust(at: b, in: layer, speed: speed)
    }

    static func dust(at p: CGPoint, in layer: SKNode, speed: Double) {
        for _ in 0..<6 {
            let d = SKShapeNode(circleOfRadius: CGFloat.random(in: 4...9))
            d.position = CGPoint(x: p.x + .random(in: -14...14), y: p.y + .random(in: -10...10))
            d.fillColor = SKColor(red: 0.55, green: 0.5, blue: 0.4, alpha: 0.55)
            d.strokeColor = .clear
            layer.addChild(d)
            d.run(.sequence([.group([.moveBy(x: .random(in: -6...6), y: 14, duration: 0.8 / speed),
                                     .scale(to: 1.8, duration: 0.8 / speed),
                                     .fadeOut(withDuration: 0.8 / speed)]),
                             .removeFromParent()]))
        }
    }

    static func smokePuff(at p: CGPoint, in layer: SKNode, speed: Double) {
        for _ in 0..<10 {
            let s = SKShapeNode(circleOfRadius: CGFloat.random(in: 8...16))
            s.position = CGPoint(x: p.x + .random(in: -10...10), y: p.y + .random(in: -8...8))
            s.fillColor = SKColor(white: 0.3, alpha: 0.6)
            s.strokeColor = .clear
            layer.addChild(s)
            s.run(.sequence([.group([.moveBy(x: .random(in: -10...10), y: 30, duration: 1.4 / speed),
                                     .scale(to: 2.2, duration: 1.4 / speed),
                                     .fadeOut(withDuration: 1.4 / speed)]),
                             .removeFromParent()]))
        }
    }
}
