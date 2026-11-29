import SpriteKit
import GameCore

/// A unit drawn as a small formation of individual soldier figures.
final class UnitNode: SKNode {
    let unitID: Int
    let side: Side
    let kind: UnitKind
    private(set) var strength: Int = 0
    private let figures = SKNode()
    private let ring: SKShapeNode
    private let orderedMark: SKShapeNode

    private static let slots: [CGPoint] = [
        CGPoint(x: -11, y: 7), CGPoint(x: 11, y: 7), CGPoint(x: -11, y: -9), CGPoint(x: 11, y: -9),
        CGPoint(x: 0, y: -1), CGPoint(x: 0, y: 15)
    ]

    init(unit: BattleUnit) {
        unitID = unit.id
        side = unit.side
        kind = unit.kind
        ring = SKShapeNode(ellipseOf: CGSize(width: 50, height: 34))
        orderedMark = SKShapeNode(circleOfRadius: 5)
        super.init()

        let shadow = SKShapeNode(ellipseOf: CGSize(width: 46, height: 26))
        shadow.fillColor = SKColor(white: 0, alpha: 0.32)
        shadow.strokeColor = .clear
        shadow.position = CGPoint(x: 3, y: -6)
        addChild(shadow)

        ring.strokeColor = Palette.sideColor(side).withAlphaComponent(0.9)
        ring.lineWidth = 2
        ring.fillColor = SKColor(white: 0, alpha: 0.12)
        ring.position = CGPoint(x: 0, y: -2)
        addChild(ring)

        orderedMark.fillColor = SKColor(red: 0.95, green: 0.80, blue: 0.30, alpha: 1)
        orderedMark.strokeColor = .black
        orderedMark.position = CGPoint(x: 22, y: 16)
        orderedMark.isHidden = true
        addChild(orderedMark)

        addChild(figures)
        update(unit: unit, ordered: false, eligible: false)
    }

    required init?(coder: NSCoder) { fatalError("not supported") }

    func update(unit: BattleUnit, ordered: Bool, eligible: Bool) {
        orderedMark.isHidden = !ordered
        ring.glowWidth = eligible ? 4 : 0
        ring.strokeColor = eligible ? SKColor(red: 0.95, green: 0.85, blue: 0.45, alpha: 1)
                                    : Palette.sideColor(side).withAlphaComponent(0.9)
        guard unit.strength != strength else { return }
        let lost = strength - unit.strength
        strength = unit.strength
        figures.removeAllChildren()
        for i in 0..<min(strength, Self.slots.count) {
            // Weapon teams: the first figure is the gun or mortar, the rest are crew.
            let f = (i == 0 && kind != .infantry) ? Self.weapon(kind) : Self.figure(side: side)
            f.position = Self.slots[i]
            figures.addChild(f)
        }
        if lost > 0 { flashCasualty() }
    }

    private static func figure(side: Side) -> SKNode {
        let n = SKNode()
        let body = SKShapeNode(rectOf: CGSize(width: 8, height: 11), cornerRadius: 3)
        body.fillColor = Palette.sideColor(side)
        body.strokeColor = SKColor(white: 0, alpha: 0.6)
        body.lineWidth = 1
        n.addChild(body)
        let head = SKShapeNode(circleOfRadius: 3.4)
        head.position = CGPoint(x: 0, y: 8)
        head.fillColor = side == .british ? SKColor(red: 0.42, green: 0.40, blue: 0.28, alpha: 1)   // brodie helmet
                                          : SKColor(red: 0.30, green: 0.32, blue: 0.32, alpha: 1)   // stahlhelm
        head.strokeColor = SKColor(white: 0, alpha: 0.6)
        n.addChild(head)
        let rifle = SKShapeNode(rect: CGRect(x: 4, y: -4, width: 1.6, height: 15))
        rifle.fillColor = SKColor(red: 0.25, green: 0.18, blue: 0.1, alpha: 1)
        rifle.strokeColor = .clear
        n.addChild(rifle)
        return n
    }

    private static func weapon(_ kind: UnitKind) -> SKNode {
        let n = SKNode()
        let metal = SKColor(red: 0.22, green: 0.23, blue: 0.22, alpha: 1)
        if kind == .machineGun {
            let body = SKShapeNode(rectOf: CGSize(width: 12, height: 7), cornerRadius: 2)
            body.fillColor = metal; body.strokeColor = .black
            n.addChild(body)
            let barrel = SKShapeNode(rect: CGRect(x: -1, y: 3, width: 2.4, height: 14))
            barrel.fillColor = metal; barrel.strokeColor = .clear
            n.addChild(barrel)
            for dx in [-5.0, 5.0] {
                let leg = SKShapeNode(rect: CGRect(x: dx - 0.8, y: -9, width: 1.6, height: 6))
                leg.fillColor = metal; leg.strokeColor = .clear
                n.addChild(leg)
            }
        } else {
            let plate = SKShapeNode(ellipseOf: CGSize(width: 12, height: 5))
            plate.fillColor = metal; plate.strokeColor = .black
            plate.position = CGPoint(x: 0, y: -5)
            n.addChild(plate)
            let tube = SKShapeNode(rectOf: CGSize(width: 4.5, height: 16), cornerRadius: 1.5)
            tube.fillColor = metal; tube.strokeColor = .black
            tube.zRotation = -0.45
            tube.position = CGPoint(x: 2, y: 2)
            n.addChild(tube)
        }
        return n
    }

    private func flashCasualty() {
        let shake = SKAction.sequence([
            .moveBy(x: 4, y: 0, duration: 0.04), .moveBy(x: -8, y: 0, duration: 0.06),
            .moveBy(x: 4, y: 0, duration: 0.04)
        ])
        figures.run(.group([shake, .sequence([.colorize(with: .red, colorBlendFactor: 0.6, duration: 0.1),
                                               .colorize(withColorBlendFactor: 0, duration: 0.3)])]))
    }
}
