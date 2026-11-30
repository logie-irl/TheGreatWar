import SpriteKit
import SwiftUI
import GameCore

enum Palette {
    static func terrainFill(_ t: Terrain) -> SKColor {
        switch t {
        case .open: return SKColor(red: 0.42, green: 0.40, blue: 0.27, alpha: 1)
        case .trench, .communicationTrench: return SKColor(red: 0.33, green: 0.27, blue: 0.18, alpha: 1)
        case .wire: return SKColor(red: 0.40, green: 0.37, blue: 0.27, alpha: 1)
        case .crater: return SKColor(red: 0.36, green: 0.32, blue: 0.22, alpha: 1)
        case .woods: return SKColor(red: 0.24, green: 0.31, blue: 0.18, alpha: 1)
        case .hills: return SKColor(red: 0.50, green: 0.47, blue: 0.32, alpha: 1)
        case .building: return SKColor(red: 0.40, green: 0.36, blue: 0.30, alpha: 1)
        case .ruins: return SKColor(red: 0.37, green: 0.34, blue: 0.29, alpha: 1)
        case .bunker: return SKColor(red: 0.35, green: 0.35, blue: 0.31, alpha: 1)
        case .road: return SKColor(red: 0.47, green: 0.43, blue: 0.32, alpha: 1)
        case .mineCrater: return SKColor(red: 0.38, green: 0.31, blue: 0.21, alpha: 1)
        case .sunkenLane: return SKColor(red: 0.36, green: 0.31, blue: 0.21, alpha: 1)
        case .fortifiedBuilding: return SKColor(red: 0.36, green: 0.32, blue: 0.27, alpha: 1)
        }
    }

    static func sideColor(_ s: Side) -> SKColor {
        s == .british ? SKColor(red: 0.66, green: 0.58, blue: 0.38, alpha: 1)
                      : SKColor(red: 0.50, green: 0.54, blue: 0.55, alpha: 1)
    }

    static let panel = Color.black.opacity(0.62)
    static let accent = Color(red: 0.80, green: 0.70, blue: 0.45)
    static let text = Color(red: 0.90, green: 0.87, blue: 0.78)
    static let dim = Color(red: 0.62, green: 0.60, blue: 0.53)
    static let british = Color(red: 0.66, green: 0.58, blue: 0.38)
    static let german = Color(red: 0.55, green: 0.60, blue: 0.62)
    static func side(_ s: Side) -> Color { s == .british ? british : german }

    /// Serif, stencil-like military feel without bundling a font.
    static func title(_ size: CGFloat) -> Font { .system(size: size, weight: .heavy, design: .serif) }
    static func body(_ size: CGFloat) -> Font { .system(size: size, weight: .regular, design: .serif) }
}
