import SpriteKit
import AppKit
import GameCore

/// Renders a GameState. Never mutates game state; reports clicks via `onHexClick`.
final class BattleScene: SKScene {
    static let hexSize: CGFloat = 46

    var onHexClick: ((HexCoord) -> Void)?
    var onHexHover: ((HexCoord?) -> Void)?
    var showGrid = true { didSet { updateGridAlpha() } }
    var animationSpeed: Double = 1.0      // 0 = animations off

    private let world = SKNode()
    private let terrainLayer = SKNode()
    private let sectorLayer = SKNode()
    private let gridLayer = SKNode()
    private let highlightLayer = SKNode()
    private let objectiveLayer = SKNode()
    private let unitLayer = SKNode()
    private let fxLayer = SKNode()
    private let cam = SKCameraNode()
    private var unitNodes: [Int: UnitNode] = [:]
    private var map: BattleMap?
    private var selecting = false
    private var lastHover: HexCoord?

    override init(size: CGSize) {
        super.init(size: size)
        scaleMode = .resizeFill
        backgroundColor = SKColor(red: 0.10, green: 0.11, blue: 0.09, alpha: 1)
        addChild(world)
        for (z, layer) in [terrainLayer, sectorLayer, gridLayer, objectiveLayer, highlightLayer, unitLayer, fxLayer].enumerated() {
            layer.zPosition = CGFloat(z * 10)
            world.addChild(layer)
        }
        addChild(cam)
        camera = cam
    }

    required init?(coder: NSCoder) { fatalError("not supported") }

    override func didMove(to view: SKView) {
        view.window?.acceptsMouseMovedEvents = true
        let area = NSTrackingArea(rect: .zero, options: [.mouseMoved, .activeInKeyWindow, .inVisibleRect],
                                  owner: view, userInfo: nil)
        view.addTrackingArea(area)
    }

    // MARK: Geometry

    static func center(_ c: HexCoord) -> CGPoint {
        let w = sqrt(3) * hexSize
        let x = w * (CGFloat(c.col) + ((c.row & 1) == 1 ? 0.5 : 0))
        let y = -hexSize * 1.5 * CGFloat(c.row)
        return CGPoint(x: x, y: y)
    }

    static func hexPath(radius: CGFloat) -> CGPath {
        let p = CGMutablePath()
        for i in 0..<6 {
            let a = CGFloat.pi / 180 * (60 * CGFloat(i) - 30)
            let pt = CGPoint(x: radius * cos(a), y: radius * sin(a))
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }

    func hex(at worldPoint: CGPoint) -> HexCoord? {
        guard let map else { return nil }
        var best: (HexCoord, CGFloat)?
        for c in map.allCoords {
            let p = Self.center(c)
            let d = hypot(p.x - worldPoint.x, p.y - worldPoint.y)
            if best == nil || d < best!.1 { best = (c, d) }
        }
        guard let b = best, b.1 < Self.hexSize else { return nil }
        return b.0
    }

    // MARK: Map

    func configure(map: BattleMap) {
        self.map = map
        terrainLayer.removeAllChildren()
        gridLayer.removeAllChildren()
        var rng = SeededRNG(seed: 0xC0FFEE)
        for c in map.allCoords {
            let t = map.terrain(at: c)
            let p = Self.center(c)
            let tile = SKShapeNode(path: Self.hexPath(radius: Self.hexSize + 0.5))
            tile.position = p
            let jitter = CGFloat(rng.next() % 100) / 100 * 0.06 - 0.03
            tile.fillColor = Palette.terrainFill(t).blended(withFraction: abs(jitter) * 4,
                                                            of: jitter > 0 ? .white : .black) ?? Palette.terrainFill(t)
            tile.strokeColor = .clear
            terrainLayer.addChild(tile)
            TerrainArt.decorate(tile, terrain: t, rng: &rng, size: Self.hexSize)

            let g = SKShapeNode(path: Self.hexPath(radius: Self.hexSize))
            g.position = p
            g.strokeColor = SKColor(white: 0.95, alpha: 0.6)
            g.lineWidth = 1
            g.fillColor = .clear
            gridLayer.addChild(g)
        }
        // Vignette-ish lighting: a soft dark border around the map.
        let first = Self.center(HexCoord(0, 0)), last = Self.center(HexCoord(map.width - 1, map.height - 1))
        let rect = CGRect(x: first.x - Self.hexSize * 2, y: last.y - Self.hexSize * 2,
                          width: last.x - first.x + Self.hexSize * 4, height: first.y - last.y + Self.hexSize * 4)
        let frame = SKShapeNode(rect: rect, cornerRadius: 12)
        frame.strokeColor = SKColor(white: 0, alpha: 0.5)
        frame.lineWidth = 18
        frame.glowWidth = 20
        frame.zPosition = 5
        terrainLayer.addChild(frame)
        cam.position = CGPoint(x: rect.midX, y: rect.midY)
        updateGridAlpha()
    }

    private func updateGridAlpha() {
        let target: CGFloat = showGrid ? (selecting ? 0.45 : 0.12) : (selecting ? 0.3 : 0)
        gridLayer.run(.fadeAlpha(to: target, duration: 0.2))
    }

    // MARK: Sync with state

    func sync(state: GameState, moves: Set<HexCoord>, targets: Set<HexCoord>, selected: HexCoord?, sectors: [Sector]) {
        let eligible = Set(GameEngine.eligibleUnits(in: state).map(\.id))
        let live = Set(state.units.map(\.id))
        for (id, node) in unitNodes where !live.contains(id) {
            node.run(.sequence([.group([.fadeOut(withDuration: dur(0.6)), .scale(to: 0.6, duration: dur(0.6))]),
                                .removeFromParent()]))
            unitNodes[id] = nil
        }
        for u in state.units {
            let node: UnitNode
            if let n = unitNodes[u.id] {
                node = n
            } else {
                node = UnitNode(unit: u)
                node.position = Self.center(u.position)
                unitLayer.addChild(node)
                unitNodes[u.id] = node
            }
            node.update(unit: u, ordered: state.ordered.contains(u.id), eligible: eligible.contains(u.id))
            let dest = Self.center(u.position)
            node.zPosition = -dest.y / 1000      // lower rows draw in front (2.5D)
            if node.position != dest {
                let a = SKAction.move(to: dest, duration: dur(0.35))
                a.timingMode = .easeInEaseOut
                node.run(a)
            }
        }

        highlightLayer.removeAllChildren()
        sectorLayer.removeAllChildren()
        objectiveLayer.removeAllChildren()
        for (i, o) in state.objectives.enumerated() {
            let holder = state.objectiveHolders[i]
            let ringColor = holder.map(Palette.sideColor) ?? SKColor(red: 0.9, green: 0.8, blue: 0.45, alpha: 1)
            let ring = SKShapeNode(path: Self.hexPath(radius: Self.hexSize - 5))
            ring.position = Self.center(o.coord)
            ring.strokeColor = ringColor
            ring.lineWidth = 3
            ring.glowWidth = 2
            ring.fillColor = ringColor.withAlphaComponent(0.10)
            objectiveLayer.addChild(ring)
            let medal = SKShapeNode(circleOfRadius: 8)
            medal.position = CGPoint(x: Self.center(o.coord).x, y: Self.center(o.coord).y + Self.hexSize * 0.62)
            medal.fillColor = ringColor
            medal.strokeColor = SKColor(white: 0, alpha: 0.7)
            medal.lineWidth = 1.5
            objectiveLayer.addChild(medal)
            let star = SKLabelNode(text: "★")
            star.fontSize = 10
            star.fontColor = .black
            star.verticalAlignmentMode = .center
            star.position = medal.position
            objectiveLayer.addChild(star)
        }
        if let map {
            for c in map.allCoords where state.sectors(of: c, for: state.activeSide).contains(where: { sectors.contains($0) }) {
                let s = SKShapeNode(path: Self.hexPath(radius: Self.hexSize - 1))
                s.position = Self.center(c)
                s.fillColor = SKColor(red: 0.9, green: 0.8, blue: 0.5, alpha: 0.06)
                s.strokeColor = .clear
                sectorLayer.addChild(s)
            }
        }
        for m in moves { addHighlight(m, fill: SKColor(red: 0.45, green: 0.75, blue: 0.4, alpha: 0.30), stroke: .clear) }
        for t in targets { addHighlight(t, fill: SKColor(red: 0.85, green: 0.2, blue: 0.15, alpha: 0.30),
                                        stroke: SKColor(red: 1, green: 0.3, blue: 0.2, alpha: 0.9)) }
        if let sel = selected {
            addHighlight(sel, fill: .clear, stroke: SKColor(red: 1, green: 0.9, blue: 0.5, alpha: 1), width: 3)
        }
        selecting = selected != nil
        updateGridAlpha()
    }

    private func addHighlight(_ c: HexCoord, fill: SKColor, stroke: SKColor, width: CGFloat = 2) {
        let h = SKShapeNode(path: Self.hexPath(radius: Self.hexSize - 3))
        h.position = Self.center(c)
        h.fillColor = fill
        h.strokeColor = stroke
        h.lineWidth = width
        highlightLayer.addChild(h)
    }

    private func dur(_ t: Double) -> TimeInterval { animationSpeed <= 0 ? 0 : t / animationSpeed }

    // MARK: Event effects (called before sync so nodes are still at their old positions)

    func play(events: [GameEvent]) {
        guard animationSpeed > 0 else { return }
        for e in events {
            switch e {
            case .diceRolled(let a, let t, _):
                guard let an = unitNodes[a], let tn = unitNodes[t] else { continue }
                Effects.rifleVolley(from: an.position, to: tn.position, in: fxLayer, speed: animationSpeed)
            case .unitDestroyed(let id, _):
                if let n = unitNodes[id] { Effects.smokePuff(at: n.position, in: fxLayer, speed: animationSpeed) }
            default: break
            }
        }
    }

    // MARK: Input: click, hover, scroll-pan, pinch-zoom

    override func mouseDown(with event: NSEvent) {
        if let c = hex(at: event.location(in: world)) { onHexClick?(c) }
    }

    override func mouseMoved(with event: NSEvent) {
        let c = hex(at: event.location(in: world))
        if c != lastHover { lastHover = c; onHexHover?(c) }
    }

    override func scrollWheel(with event: NSEvent) {
        let s = cam.xScale
        cam.position.x -= event.scrollingDeltaX * s
        cam.position.y += event.scrollingDeltaY * s
    }

    override func magnify(with event: NSEvent) {
        zoom(by: 1 - event.magnification)
    }

    func zoom(by factor: CGFloat) {
        let s = min(2.5, max(0.5, cam.xScale * factor))
        cam.setScale(s)
    }

    func resetCamera() {
        guard let map else { return }
        let a = Self.center(HexCoord(0, 0)), b = Self.center(HexCoord(map.width - 1, map.height - 1))
        cam.run(.group([.move(to: CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2), duration: 0.3),
                        .scale(to: 1, duration: 0.3)]))
    }
}
