import SpriteKit
import GameCore

/// Tanks drawn in code, seen from above with the nose up the screen (original art, no external assets).
enum TankArt {
    static func paint(_ side: Side) -> (hull: SKColor, dark: SKColor, light: SKColor) {
        switch side {
        case .british:
            return (SKColor(red: 0.42, green: 0.40, blue: 0.27, alpha: 1), SKColor(red: 0.28, green: 0.27, blue: 0.18, alpha: 1),
                    SKColor(red: 0.54, green: 0.52, blue: 0.36, alpha: 1))
        case .german:
            return (SKColor(red: 0.44, green: 0.46, blue: 0.43, alpha: 1), SKColor(red: 0.29, green: 0.31, blue: 0.29, alpha: 1),
                    SKColor(red: 0.56, green: 0.58, blue: 0.54, alpha: 1))
        }
    }

    private static func box(_ r: CGRect, _ fill: SKColor, corner: CGFloat = 1.5, line: CGFloat = 0.9) -> SKShapeNode {
        SoldierArt.rect(r, fill, corner: corner, line: line)
    }

    /// The tank model for a unit. `state.captured` paints a Mark IV in its captor's colours.
    static func hull(_ side: Side, state: TankState) -> SKNode {
        let n = SKNode()
        let c = paint(side)
        let track = SKColor(red: 0.16, green: 0.15, blue: 0.13, alpha: 1)
        let ditched = state.condition == .ditched

        // Ground shadow, and churned mud under a tank that has bogged.
        n.addChild(SoldierArt.ellipse(CGRect(x: -17, y: -24, width: 40, height: 44), SKColor(white: 0, alpha: 0.30), line: 0))
        if state.condition != .operational {
            let mud = SKShapeNode(ellipseOf: CGSize(width: 54, height: 48))
            mud.fillColor = SKColor(red: 0.24, green: 0.18, blue: 0.11, alpha: 0.85)
            mud.strokeColor = SKColor(red: 0.14, green: 0.10, blue: 0.06, alpha: 0.7)
            mud.position = CGPoint(x: 0, y: -2)
            n.addChild(mud)
        }

        let body = SKNode()
        switch state.model {
        case .markIVMale, .markIVFemale, .markIMale, .markIFemale:
            // Rhomboid: the tracks run right round the hull, with a sponson on each side.
            for x in [-13.0, 7.0] as [CGFloat] {
                body.addChild(box(CGRect(x: x, y: -20, width: 6, height: 40), track, corner: 2.5))
                for i in 0..<9 {      // track plates
                    body.addChild(SoldierArt.stroke(CGPoint(x: x + 0.8, y: -18 + CGFloat(i) * 4.5), CGPoint(x: x + 5.2, y: -18 + CGFloat(i) * 4.5),
                                                    SKColor(white: 0.36, alpha: 0.8), width: 0.7))
                }
            }
            body.addChild(box(CGRect(x: -8, y: -17, width: 16, height: 34), c.hull, corner: 2))
            body.addChild(box(CGRect(x: -6, y: 2, width: 12, height: 9), c.light, corner: 1.2, line: 0.6))       // cab roof
            body.addChild(box(CGRect(x: -2.2, y: -12, width: 4.4, height: 9), c.dark, corner: 0.8, line: 0.5))   // engine louvres
            let male = state.model.spec.male
            for dir in [-1.0, 1.0] as [CGFloat] {
                body.addChild(box(CGRect(x: dir > 0 ? 12 : -18, y: -3, width: 6, height: male ? 12 : 9), c.hull, corner: 1.5))
                let mount = CGPoint(x: dir * 15, y: male ? 6 : 3.5)
                if male {
                    body.addChild(SoldierArt.stroke(mount, CGPoint(x: dir * 17.5, y: 15), SoldierArt.steel, width: 2.0))   // 6-pounder
                } else {
                    body.addChild(SoldierArt.stroke(mount, CGPoint(x: dir * 18.5, y: 8), SoldierArt.steel, width: 1.1))     // machine guns
                    body.addChild(SoldierArt.stroke(CGPoint(x: dir * 15, y: -1), CGPoint(x: dir * 18.5, y: -3), SoldierArt.steel, width: 1.1))
                }
            }
            // Recognition stripes on the nose (white-red-white), or the captor's cross.
            if side == .british {
                for (i, colour) in [SKColor.white, SKColor(red: 0.72, green: 0.12, blue: 0.10, alpha: 1), SKColor.white].enumerated() {
                    body.addChild(box(CGRect(x: -6 + CGFloat(i) * 4, y: 12.5, width: 4, height: 3.6), colour, corner: 0, line: 0.3))
                }
            } else {
                body.addChild(cross(at: CGPoint(x: 0, y: 14), size: 5))
            }
        case .whippet:
            // Low twin tracks with the engine forward and a fixed cab at the back, bristling with machine guns.
            for x in [-12.0, 7.0] as [CGFloat] {
                body.addChild(box(CGRect(x: x, y: -18, width: 5, height: 36), track, corner: 2.2))
                for i in 0..<8 {
                    body.addChild(SoldierArt.stroke(CGPoint(x: x + 0.7, y: -16 + CGFloat(i) * 4.5), CGPoint(x: x + 4.3, y: -16 + CGFloat(i) * 4.5),
                                                    SKColor(white: 0.36, alpha: 0.8), width: 0.7))
                }
            }
            body.addChild(box(CGRect(x: -7, y: -4, width: 14, height: 20), c.hull, corner: 1.5))             // engine deck
            body.addChild(box(CGRect(x: -2, y: 2, width: 4, height: 11), c.dark, corner: 0.8, line: 0.5))    // louvres
            body.addChild(box(CGRect(x: -8, y: -16, width: 16, height: 13), c.light, corner: 1.5, line: 0.7))  // cab
            for (from, to) in [(CGPoint(x: -8, y: -9), CGPoint(x: -13.5, y: -8)), (CGPoint(x: 8, y: -9), CGPoint(x: 13.5, y: -8)),
                               (CGPoint(x: 0, y: -3), CGPoint(x: 0, y: 1.5)), (CGPoint(x: 0, y: -16), CGPoint(x: 0, y: -20))] {
                body.addChild(SoldierArt.stroke(from, to, SoldierArt.steel, width: 1.1))
            }
            if side == .british {
                for (i, colour) in [SKColor.white, SKColor(red: 0.72, green: 0.12, blue: 0.10, alpha: 1), SKColor.white].enumerated() {
                    body.addChild(box(CGRect(x: -6 + CGFloat(i) * 4, y: 12, width: 4, height: 3.2), colour, corner: 0, line: 0.3))
                }
            } else {
                body.addChild(cross(at: CGPoint(x: 0, y: 9), size: 4.5))
            }
        case .a7v, .schneider, .saintChamond:
            // A tall armoured box on a hidden running gear, cannon in the nose, machine guns all round.
            body.addChild(box(CGRect(x: -12, y: -19, width: 24, height: 38), track, corner: 3))
            body.addChild(box(CGRect(x: -11, y: -18, width: 22, height: 36), c.hull, corner: 3))
            body.addChild(box(CGRect(x: -6, y: -5, width: 12, height: 12), c.light, corner: 1.5, line: 0.6))     // commander's cupola
            body.addChild(SoldierArt.stroke(CGPoint(x: 0, y: 16), CGPoint(x: 0, y: 25), SoldierArt.steel, width: 2.2))  // 57 mm gun
            for dir in [-1.0, 1.0] as [CGFloat] {
                for y in [-10.0, 9.0] as [CGFloat] {
                    body.addChild(SoldierArt.stroke(CGPoint(x: dir * 10, y: y), CGPoint(x: dir * 14.5, y: y + 1.5), SoldierArt.steel, width: 1.1))
                }
            }
            if side == .german { body.addChild(cross(at: CGPoint(x: 0, y: -12), size: 5.5)) }
        }
        if ditched {
            // Hatches thrown open and the hull blackened: abandoned.
            body.addChild(box(CGRect(x: -4, y: 3, width: 8, height: 7), SKColor(white: 0.03, alpha: 1), corner: 1, line: 0.4))
            let soot = SKShapeNode(ellipseOf: CGSize(width: 30, height: 36))
            soot.fillColor = SKColor(white: 0, alpha: 0.38)
            soot.strokeColor = .clear
            body.addChild(soot)
        }
        if state.condition != .operational {
            // Mud over the track ends and thrown up the hull: the tank has sunk to its belly.
            let mudColour = SKColor(red: 0.27, green: 0.20, blue: 0.12, alpha: 1)
            for (x, y, w, h) in [(-12.0, -19.0, 12.0, 9.0), (10.0, -18.0, 12.0, 9.0), (-11.0, 17.0, 11.0, 8.0), (11.0, 18.0, 11.0, 7.0), (0.0, -20.0, 16.0, 7.0)] as [(CGFloat, CGFloat, CGFloat, CGFloat)] {
                let splash = SKShapeNode(ellipseOf: CGSize(width: w, height: h))
                splash.position = CGPoint(x: x, y: y)
                splash.fillColor = mudColour
                splash.strokeColor = SKColor(red: 0.13, green: 0.09, blue: 0.05, alpha: 0.8)
                splash.lineWidth = 0.6
                body.addChild(splash)
            }
            for (x, y) in [(-4.0, -9.0), (5.0, 4.0), (-6.0, 9.0), (3.0, -14.0)] as [(CGFloat, CGFloat)] {
                let spot = SKShapeNode(circleOfRadius: 1.4)
                spot.position = CGPoint(x: x, y: y)
                spot.fillColor = mudColour
                spot.strokeColor = .clear
                body.addChild(spot)
            }
        }
        // A bogged tank sits nose down and askew.
        body.zRotation = state.condition == .operational ? 0 : (state.condition == .ditched ? 0.22 : 0.12)
        n.addChild(body)
        return n
    }

    /// A plain straight-armed cross, as painted on German armour in 1918.
    static func cross(at p: CGPoint, size: CGFloat) -> SKNode {
        let n = SKNode()
        n.position = p
        for (w, colour) in [(CGFloat(2.6), SKColor.white), (CGFloat(1.6), SKColor(white: 0.05, alpha: 1))] {
            n.addChild(SoldierArt.stroke(CGPoint(x: -size / 2, y: 0), CGPoint(x: size / 2, y: 0), colour, width: w))
            n.addChild(SoldierArt.stroke(CGPoint(x: 0, y: -size / 2), CGPoint(x: 0, y: size / 2), colour, width: w))
        }
        return n
    }

    /// A plate naming a tank's condition: amber "BOGGED" (pulsing), dark red "DITCHED".
    static func statusTag(_ condition: TankCondition) -> SKNode {
        let n = SKNode()
        let bogged = condition == .boggedDown
        let label = SKLabelNode(fontNamed: "Georgia-Bold")
        label.text = bogged ? "BOGGED" : "DITCHED"
        label.fontSize = 8.5
        label.fontColor = bogged ? SKColor(white: 0.06, alpha: 1) : .white
        label.verticalAlignmentMode = .center
        label.horizontalAlignmentMode = .center
        let plate = SKShapeNode(rectOf: CGSize(width: label.frame.width + 12, height: 13), cornerRadius: 3)
        plate.fillColor = bogged ? SKColor(red: 0.95, green: 0.68, blue: 0.16, alpha: 1) : SKColor(red: 0.55, green: 0.10, blue: 0.08, alpha: 1)
        plate.strokeColor = SKColor(white: 0, alpha: 0.85)
        plate.lineWidth = 1
        n.addChild(plate)
        n.addChild(label)
        if bogged {
            n.run(.repeatForever(.sequence([.fadeAlpha(to: 0.55, duration: 0.7), .fadeAlpha(to: 1, duration: 0.7)])))
        }
        return n
    }

    /// One tank token, shown beside the model: a brass disc with a track pattern.
    static func token() -> SKNode {
        let n = SKNode()
        n.addChild(SoldierArt.ellipse(CGRect(x: -3.6, y: -3.6, width: 7.2, height: 7.2), SoldierArt.brass, line: 0.8))
        n.addChild(SoldierArt.stroke(CGPoint(x: -1.8, y: 0), CGPoint(x: 1.8, y: 0), SKColor(white: 0.1, alpha: 0.8), width: 1.2))
        return n
    }

    /// What is left on the field when a tank is destroyed.
    static func wreck() -> SKNode {
        let n = SKNode()
        let burnt = SKColor(red: 0.10, green: 0.09, blue: 0.08, alpha: 1)
        n.addChild(SoldierArt.ellipse(CGRect(x: -22, y: -20, width: 44, height: 40), SKColor(white: 0, alpha: 0.35), line: 0))
        n.addChild(box(CGRect(x: -13, y: -19, width: 26, height: 38), burnt, corner: 3))
        n.addChild(box(CGRect(x: -7, y: -15, width: 14, height: 30), SKColor(red: 0.17, green: 0.14, blue: 0.11, alpha: 1), corner: 2, line: 0.5))
        n.addChild(SoldierArt.stroke(CGPoint(x: -9, y: 6), CGPoint(x: 6, y: -9), SKColor(white: 0.02, alpha: 1), width: 2.2))   // split armour
        n.alpha = 0.92
        return n
    }
}
