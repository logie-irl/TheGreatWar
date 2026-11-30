import SpriteKit
import GameCore

/// A unit drawn as a small formation of individual figures on a base.
/// Infantry: four riflemen. Weapon teams: the gun or mortar plus three kneeling crew; crew fall first.
final class UnitNode: SKNode {
    let unitID: Int
    let side: Side
    let kind: UnitKind
    private(set) var strength: Int = 0
    private let figuresLayer = SKNode()
    private var figures: [SKNode] = []
    private let ring: SKShapeNode
    private let orderedMark: SKShapeNode

    /// Formation slots (index 0 is the weapon for weapon teams).
    private static let infantrySlots: [CGPoint] = [CGPoint(x: -11, y: 7), CGPoint(x: 10, y: 8), CGPoint(x: -9, y: -9), CGPoint(x: 12, y: -8)]
    private static let teamSlots: [CGPoint] = [CGPoint(x: 0, y: 2), CGPoint(x: -15, y: -6), CGPoint(x: 15, y: -6), CGPoint(x: 0, y: -14)]

    init(unit: BattleUnit) {
        unitID = unit.id
        side = unit.side
        kind = unit.kind
        ring = SKShapeNode(ellipseOf: CGSize(width: 58, height: 36))
        orderedMark = SKShapeNode(circleOfRadius: 5)
        super.init()

        let base = SKShapeNode(ellipseOf: CGSize(width: 56, height: 34))
        base.fillColor = SKColor(white: 0, alpha: 0.18)
        base.strokeColor = .clear
        base.position = CGPoint(x: 0, y: -4)
        addChild(base)

        ring.strokeColor = Palette.sideColor(side).withAlphaComponent(0.75)
        ring.lineWidth = 1.6
        ring.fillColor = .clear
        ring.position = CGPoint(x: 0, y: -4)
        addChild(ring)

        addChild(figuresLayer)

        let badge = SoldierArt.badge(kind, side: side)
        badge.position = CGPoint(x: -26, y: 13)
        badge.zPosition = 5
        addChild(badge)

        orderedMark.fillColor = SKColor(red: 0.95, green: 0.80, blue: 0.30, alpha: 1)
        orderedMark.strokeColor = .black
        orderedMark.position = CGPoint(x: 26, y: 13)
        orderedMark.zPosition = 5
        orderedMark.isHidden = true
        addChild(orderedMark)

        buildFigures(count: unit.strength)
        strength = unit.strength
        update(unit: unit, ordered: false, eligible: false)
    }

    required init?(coder: NSCoder) { fatalError("not supported") }

    private func buildFigures(count: Int) {
        figuresLayer.removeAllChildren()
        figures = []
        let slots = kind == .infantry ? Self.infantrySlots : Self.teamSlots
        // Weapons face the enemy: British fire up the board, Germans down.
        let weaponFacing: CGFloat = side == .british ? 0 : .pi
        for i in 0..<min(max(count, 0), slots.count) {
            let f: SKNode
            switch (kind, i) {
            case (.machineGun, 0): f = SoldierArt.machineGun(side); f.zRotation = weaponFacing
            case (.mortar, 0): f = SoldierArt.mortar(side); f.zRotation = weaponFacing
            case (.infantry, _): f = SoldierArt.rifleman(side, pose: (i + unitID) % 4)
            default: f = SoldierArt.crewman(side, pose: i)
            }
            f.position = slots[i]
            f.zPosition = -slots[i].y / 100     // lower figures overlap higher ones
            figuresLayer.addChild(f)
            figures.append(f)
            // Subtle idle life: a small breathing bob, out of step between figures.
            let bob = SKAction.sequence([.moveBy(x: 0, y: 0.7, duration: 0.9), .moveBy(x: 0, y: -0.7, duration: 0.9)])
            bob.timingMode = .easeInEaseOut
            f.run(.sequence([.wait(forDuration: Double((i * 37 + unitID * 13) % 10) / 10),
                             .repeatForever(bob)]))
        }
    }

    /// Ordered dot and eligibility ring only (no change to figures or position).
    func setMarks(ordered: Bool, eligible: Bool) {
        orderedMark.isHidden = !ordered
        ring.glowWidth = eligible ? 4 : 0
        ring.lineWidth = eligible ? 2.4 : 1.6
        ring.strokeColor = eligible ? SKColor(red: 0.95, green: 0.85, blue: 0.45, alpha: 1)
                                    : Palette.sideColor(side).withAlphaComponent(0.75)
    }

    func update(unit: BattleUnit, ordered: Bool, eligible: Bool) {
        setMarks(ordered: ordered, eligible: eligible)
        guard unit.strength != strength else { return }
        if unit.strength < strength {
            // Topple the lost figures (last in the list first, so weapon teams lose crew before the gun).
            let lost = figures.suffix(from: max(0, unit.strength))
            for f in lost { topple(f) }
            figures.removeLast(lost.count)
            run(.sequence([.moveBy(x: 3, y: 0, duration: 0.04), .moveBy(x: -6, y: 0, duration: 0.06),
                           .moveBy(x: 3, y: 0, duration: 0.04)]))
        } else {
            buildFigures(count: unit.strength)
        }
        strength = unit.strength
    }

    private func topple(_ f: SKNode) {
        f.removeAllActions()
        let side: CGFloat = f.position.x >= 0 ? -1 : 1
        let fall = SKAction.group([.rotate(byAngle: side * .pi / 2, duration: 0.35),
                                   .moveBy(x: -side * 4, y: -4, duration: 0.35)])
        fall.timingMode = .easeIn
        f.run(.sequence([fall, .wait(forDuration: 0.9), .fadeOut(withDuration: 0.6), .removeFromParent()]))
    }
}
