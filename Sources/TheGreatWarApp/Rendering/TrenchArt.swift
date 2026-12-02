import SpriteKit
import GameCore

/// Shell craters: irregular bowls with thrown-up spoil, darkened centres, clods and debris.
enum CraterArt {
    static let earthLight = SKColor(red: 0.56, green: 0.49, blue: 0.35, alpha: 1)
    static let earthDark = SKColor(red: 0.26, green: 0.20, blue: 0.13, alpha: 1)
    static let clod = SKColor(red: 0.30, green: 0.24, blue: 0.16, alpha: 1)
    static let water = SKColor(red: 0.34, green: 0.39, blue: 0.40, alpha: 1)

    static func addCrater(to parent: SKNode, radius: CGFloat, at point: CGPoint, rng: SeededRNGBox, subtle: Bool = false) {
        let c = SKNode()
        c.position = point
        c.zRotation = rng.spread(0.5)
        let strength: CGFloat = subtle ? 0.45 : 1

        // Thrown-up spoil ring.
        let spoil = SKShapeNode(path: Blob.path(radius: radius * 1.4, squash: 0.74, jag: 0.35, points: 16, rng: rng))
        spoil.fillColor = earthLight.withAlphaComponent(0.55 * strength)
        spoil.strokeColor = .clear
        c.addChild(spoil)

        // Clods scattered beyond the rim.
        for _ in 0..<(subtle ? 4 : 9) {
            let a = rng.unit() * .pi * 2
            let d = radius * (1.25 + rng.unit() * 0.55)
            let r = 0.8 + rng.unit() * (subtle ? 1.2 : 2.0)
            let n = SKShapeNode(path: Blob.path(radius: r, squash: 0.8, jag: 0.5, points: 6, rng: rng))
            n.position = CGPoint(x: cos(a) * d, y: sin(a) * d * 0.74)
            n.fillColor = clod.withAlphaComponent(0.85 * strength)
            n.strokeColor = .clear
            c.addChild(n)
        }

        // The bowl, a lit lip on the far edge, and a dark centre.
        let bowlPath = Blob.path(radius: radius, squash: 0.72, jag: 0.28, points: 14, rng: rng)
        let bowl = SKShapeNode(path: bowlPath)
        bowl.fillColor = earthDark.withAlphaComponent(0.9 * strength + 0.1)
        bowl.strokeColor = earthLight.withAlphaComponent(0.5 * strength)
        bowl.lineWidth = 1.4
        c.addChild(bowl)
        let shade = SoftTextures.sprite(SoftTextures.shade, color: SKColor(red: 0.06, green: 0.05, blue: 0.03, alpha: 1),
                                        diameter: radius * 1.5, alpha: 0.75 * strength)
        shade.yScale = 0.7
        shade.position = CGPoint(x: radius * 0.05, y: -radius * 0.08)
        c.addChild(shade)

        if !subtle && rng.chance(0.4) {
            let puddle = SKShapeNode(path: Blob.path(radius: radius * 0.38, squash: 0.6, jag: 0.3, points: 10, rng: rng))
            puddle.fillColor = water.withAlphaComponent(0.8)
            puddle.strokeColor = SKColor(white: 0.85, alpha: 0.22)
            puddle.lineWidth = 0.6
            puddle.position = CGPoint(x: radius * 0.06, y: -radius * 0.12)
            c.addChild(puddle)
        }
        if !subtle && rng.chance(0.55) {
            // A splintered timber or picket blown into the crater.
            let splinter = SKShapeNode(rect: CGRect(x: -radius * 0.45, y: -0.9, width: radius * 0.9, height: 1.8), cornerRadius: 0.6)
            splinter.fillColor = SoldierArt.wood
            splinter.strokeColor = SKColor(white: 0, alpha: 0.5)
            splinter.lineWidth = 0.5
            splinter.zRotation = rng.spread(1.2)
            splinter.position = CGPoint(x: rng.spread(radius * 0.6), y: radius * 0.75)
            c.addChild(splinter)
        }
        parent.addChild(c)
    }
}

/// Connected trench lines: zig-zag fire bays, sandbag parapets, timber revetments, duckboards,
/// with the occasional dugout entrance and scaling ladder.
enum TrenchArt {
    static let sand = SKColor(red: 0.70, green: 0.63, blue: 0.46, alpha: 1)
    static let cut = SKColor(red: 0.16, green: 0.12, blue: 0.08, alpha: 1)
    static let wall = SKColor(red: 0.25, green: 0.19, blue: 0.13, alpha: 1)
    static let duckboard = SKColor(red: 0.52, green: 0.39, blue: 0.23, alpha: 1)
    static let spoil = SKColor(red: 0.53, green: 0.46, blue: 0.32, alpha: 1)

    static func isTrench(_ t: Terrain) -> Bool { t == .trench || t == .communicationTrench }

    /// Draws all trench hexes as one network. `center` maps a hex to its scene position.
    static func network(map: BattleMap, hexSize: CGFloat, center: (HexCoord) -> CGPoint) -> SKNode {
        let root = SKNode()
        let rng = SeededRNGBox(seed: 0x7E2C4)
        let halfWidth = sqrt(3) * hexSize / 2

        for c in map.allCoords where isTrench(map.terrain(at: c)) {
            let main = map.terrain(at: c) == .trench
            let p = center(c)
            // Which way is the enemy? Trenches in the top half face down the board and vice versa.
            // The enemy is up the screen for trenches in the lower half as drawn; with the board
            // turned round that is the other half of the rows.
            let enemyUp: CGFloat = (c.row >= map.height / 2) != Palette.boardFlipped ? 1 : -1
            let links = c.neighbors().filter { map.contains($0) && isTrench(map.terrain(at: $0)) }
            var segments: [(CGPoint, CGPoint)] = []
            for n in links where (n.row, n.col) > (c.row, c.col) {
                segments.append((p, center(n)))
            }
            let sameRow = links.filter { $0.row == c.row }
            if sameRow.isEmpty || c.col == 0 || c.col == map.width - 1 {
                // Run the line to the hex edge so trench ends don't stop abruptly mid-hex.
                // Lower columns are to the left, unless the board is turned round.
                let lowerSide: CGFloat = Palette.boardFlipped ? 1 : -1
                if !sameRow.contains(where: { $0.col < c.col }) {
                    segments.append((CGPoint(x: p.x + lowerSide * halfWidth * 0.95, y: p.y), p))
                }
                if !sameRow.contains(where: { $0.col > c.col }) {
                    segments.append((p, CGPoint(x: p.x - lowerSide * halfWidth * 0.95, y: p.y)))
                }
            }
            for (a, b) in segments {
                root.addChild(segment(from: a, to: b, enemyUp: enemyUp, main: main, rng: rng))
            }
            if main && rng.chance(0.3) {
                root.addChild(dugout(at: CGPoint(x: p.x + rng.spread(hexSize * 0.35), y: p.y - enemyUp * 15), enemyUp: enemyUp))
            }
            if main && rng.chance(0.3) {
                root.addChild(ladder(at: CGPoint(x: p.x + rng.spread(hexSize * 0.45), y: p.y + enemyUp * 6), enemyUp: enemyUp))
            }
        }
        return root
    }

    /// Fire-bay zig-zag between two points.
    static func bays(from a: CGPoint, to b: CGPoint) -> [CGPoint] {
        let dx = b.x - a.x, dy = b.y - a.y
        let len = max(hypot(dx, dy), 0.001)
        let nx = -dy / len, ny = dx / len
        let profile: [(CGFloat, CGFloat)] = [(0, 0), (0.12, 3.5), (0.38, 3.5), (0.5, -3.2), (0.8, -3.2), (0.92, 0), (1, 0)]
        return profile.map { t, off in CGPoint(x: a.x + dx * t + nx * off, y: a.y + dy * t + ny * off) }
    }

    static func polyline(_ pts: [CGPoint]) -> CGPath {
        let p = CGMutablePath()
        p.addLines(between: pts)
        return p
    }

    static func line(_ path: CGPath, color: SKColor, width: CGFloat) -> SKShapeNode {
        let n = SKShapeNode(path: path)
        n.strokeColor = color
        n.lineWidth = width
        n.lineCap = .round
        n.lineJoin = .round
        return n
    }

    static func segment(from a: CGPoint, to b: CGPoint, enemyUp: CGFloat, main: Bool, rng: SeededRNGBox) -> SKNode {
        let node = SKNode()
        let pts = bays(from: a, to: b)
        let path = polyline(pts)
        let w: CGFloat = main ? 1 : 0.7

        node.addChild(line(path, color: spoil.withAlphaComponent(0.55), width: 22 * w))   // parapet / parados earth
        if main {
            // Sandbags along both lips; a second course on the side facing the enemy.
            for (i, (p, angle)) in samples(pts, spacing: 5.6).enumerated() {
                let nx = -sin(angle), ny = cos(angle)
                let enemySign: CGFloat = ny * enemyUp >= 0 ? 1 : -1
                var offsets: [CGFloat] = [8.4, -8.4]
                offsets.append(11.6 * enemySign)
                for off in offsets {
                    if off == 11.6 * enemySign && i % 2 == 1 { continue }
                    let bag = SKShapeNode(rect: CGRect(x: -2.6, y: -1.7, width: 5.2, height: 3.4), cornerRadius: 1.4)
                    let tone = 0.9 + rng.unit() * 0.2
                    bag.fillColor = SKColor(red: 0.70 * tone, green: 0.63 * tone, blue: 0.46 * tone, alpha: 1)
                    bag.strokeColor = SKColor(white: 0, alpha: 0.45)
                    bag.lineWidth = 0.5
                    bag.position = CGPoint(x: p.x + nx * off, y: p.y + ny * off)
                    bag.zRotation = angle + rng.spread(0.15)
                    node.addChild(bag)
                }
            }
        }
        if GraphicsOptions.terrain {
            // The sunlit lip throws a shadow into the cut, which gives the trench its depth.
            let shade = line(path, color: SKColor(white: 0, alpha: 0.32), width: 12.5 * w)
            shade.position = CGPoint(x: 1.8, y: -1.8)
            node.addChild(shade)
        }
        node.addChild(line(path, color: cut, width: 11 * w))
        node.addChild(line(path, color: wall, width: 7.5 * w))
        if GraphicsOptions.terrain {
            let lit = line(path, color: SKColor(red: 0.42, green: 0.33, blue: 0.22, alpha: 0.55), width: 1.4 * w)
            lit.position = CGPoint(x: -2.4 * w, y: 2.4 * w)
            node.addChild(lit)
        }
        // Timber revetment posts along both walls.
        for (p, angle) in samples(pts, spacing: 11) {
            let nx = -sin(angle), ny = cos(angle)
            for off in [4.6 * w, -4.6 * w] {
                let post = SKShapeNode(rect: CGRect(x: -0.8, y: -1.4, width: 1.6, height: 2.8))
                post.fillColor = SoldierArt.wood
                post.strokeColor = .clear
                post.position = CGPoint(x: p.x + nx * off, y: p.y + ny * off)
                post.zRotation = angle
                node.addChild(post)
            }
        }
        // Duckboards along the floor.
        let boards = SKShapeNode(path: path.copy(dashingWithPhase: 0, lengths: [2.2, 2.0]))
        boards.strokeColor = duckboard
        boards.lineWidth = 3.4 * w
        node.addChild(boards)
        return node
    }

    /// Points along a polyline at a fixed spacing, with the local direction angle.
    static func samples(_ pts: [CGPoint], spacing: CGFloat) -> [(CGPoint, CGFloat)] {
        var out: [(CGPoint, CGFloat)] = []
        var carry: CGFloat = spacing / 2
        for i in 0..<(pts.count - 1) {
            let a = pts[i], b = pts[i + 1]
            let len = hypot(b.x - a.x, b.y - a.y)
            guard len > 0.01 else { continue }
            let ang = atan2(b.y - a.y, b.x - a.x)
            var d = carry
            while d < len {
                out.append((CGPoint(x: a.x + (b.x - a.x) * d / len, y: a.y + (b.y - a.y) * d / len), ang))
                d += spacing
            }
            carry = d - len
        }
        return out
    }

    static func dugout(at p: CGPoint, enemyUp: CGFloat) -> SKNode {
        let n = SKNode()
        n.position = p
        let roof = SKShapeNode(rect: CGRect(x: -8, y: -5, width: 16, height: 10), cornerRadius: 2)
        roof.fillColor = spoil
        roof.strokeColor = SKColor(white: 0, alpha: 0.35)
        n.addChild(roof)
        let door = SKShapeNode(rect: CGRect(x: -4, y: -3, width: 8, height: 6), cornerRadius: 0.5)
        door.fillColor = SKColor(red: 0.05, green: 0.04, blue: 0.03, alpha: 1)
        door.strokeColor = SoldierArt.wood
        door.lineWidth = 1.6
        n.addChild(door)
        let lintel = SKShapeNode(rect: CGRect(x: -5.5, y: 2.4, width: 11, height: 1.8))
        lintel.fillColor = SoldierArt.wood
        lintel.strokeColor = .clear
        n.addChild(lintel)
        for x in [-6.5, 6.5] as [CGFloat] {
            let bag = SKShapeNode(rect: CGRect(x: x - 2.4, y: 3.5, width: 4.8, height: 3.2), cornerRadius: 1.3)
            bag.fillColor = sand
            bag.strokeColor = SKColor(white: 0, alpha: 0.45)
            bag.lineWidth = 0.5
            n.addChild(bag)
        }
        n.zRotation = enemyUp > 0 ? 0 : .pi
        return n
    }

    static func ladder(at p: CGPoint, enemyUp: CGFloat) -> SKNode {
        let n = SKNode()
        n.position = p
        for x in [-2.4, 2.4] as [CGFloat] {
            let rail = SKShapeNode(rect: CGRect(x: x - 0.7, y: -5, width: 1.4, height: 12))
            rail.fillColor = SoldierArt.wood
            rail.strokeColor = SKColor(white: 0, alpha: 0.4)
            rail.lineWidth = 0.4
            n.addChild(rail)
        }
        for y in [-3.0, 0.5, 4.0] as [CGFloat] {
            let rung = SKShapeNode(rect: CGRect(x: -2.4, y: y - 0.5, width: 4.8, height: 1))
            rung.fillColor = SKColor(red: 0.55, green: 0.40, blue: 0.24, alpha: 1)
            rung.strokeColor = .clear
            n.addChild(rung)
        }
        n.zRotation = (enemyUp > 0 ? 0 : .pi) + 0.15
        return n
    }
}
