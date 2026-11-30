import SwiftUI
import GameCore

/// Combat cards: dark-maroon faces with the HQ cost in a wax-seal badge, so they never get
/// confused with the brass-and-parchment Command Cards. Original artwork (SF Symbols + gradients).
extension CombatEffect {
    var symbol: String {
        switch self {
        case .machineGunBarrage: return "dot.radiowaves.right"
        case .mortarBarrage: return "scope"
        case .messengerPigeons: return "bird.fill"
        case .gasAttack: return "aqi.medium"
        case .threeOnAMatch: return "flame.fill"
        case .physician: return "cross.case.fill"
        case .stretcherBearer: return "figure.walk.motion"
        case .handGrenade: return "burst.fill"
        case .lice: return "ant.fill"
        case .buttAndBayonet: return "shield.lefthalf.filled"
        case .returnFire: return "arrow.uturn.backward.circle.fill"
        case .improvedLogistics: return "shippingbox.fill"
        case .battleFury: return "bolt.fill"
        }
    }
}

extension CombatTiming {
    var short: String {
        switch self {
        case .withCommand: return "WITH COMMAND CARD"
        case .beforeOwnCloseCombat: return "BEFORE CLOSE COMBAT"
        case .beforeOwnCombat: return "BEFORE YOUR ATTACK"
        case .afterEnemyCloseCombat: return "ENEMY CLOSE COMBAT"
        case .afterEnemyRangedCombat: return "ENEMY RANGED FIRE"
        case .endOfTurn: return "END OF TURN"
        case .afterOwnCloseCombat: return "AFTER YOUR CLOSE COMBAT"
        }
    }
}

private let maroon = Color(red: 0.32, green: 0.07, blue: 0.07)
private let maroonDark = Color(red: 0.14, green: 0.03, blue: 0.03)
private let brass = Color(red: 0.86, green: 0.70, blue: 0.38)
private let parchment = Color(red: 0.92, green: 0.86, blue: 0.72)

/// HQ cost as a red wax seal.
struct HQBadge: View {
    let cost: Int
    var size: CGFloat = 30
    var body: some View {
        ZStack {
            Circle().fill(RadialGradient(colors: [Color(red: 0.75, green: 0.12, blue: 0.10), Color(red: 0.36, green: 0.04, blue: 0.04)],
                                         center: .init(x: 0.4, y: 0.35), startRadius: 0, endRadius: size * 0.6))
            Circle().strokeBorder(brass.opacity(0.8), lineWidth: 1.2)
            VStack(spacing: -2) {
                Text("\(cost)").font(.system(size: size * 0.45, weight: .black, design: .serif))
                Text("HQ").font(.system(size: size * 0.22, weight: .heavy, design: .serif))
            }
            .foregroundStyle(parchment)
        }
        .frame(width: size, height: size)
        .shadow(color: .black.opacity(0.5), radius: 2, y: 1)
    }
}

/// Full-size combat card face (same footprint as a Command Card).
struct CombatCardFace: View {
    let card: CombatCard
    var highlighted = false

    var body: some View {
        Group {
            if let photo = CardArt.shared.image(for: card.definitionID) {
                Image(nsImage: photo).resizable().interpolation(.high).aspectRatio(contentMode: .fill)
            } else {
                drawn
            }
        }
        .frame(width: CardFace.size.width, height: CardFace.size.height)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(highlighted ? Color.white : brass.opacity(0.8),
                                                                  lineWidth: highlighted ? 2.5 : 1.4))
        .shadow(color: highlighted ? brass.opacity(0.7) : .black.opacity(0.55), radius: highlighted ? 12 : 5, y: 3)
    }

    private var drawn: some View {
        VStack(spacing: 0) {
            Text(card.name.uppercased())
                .font(.system(size: 11.5, weight: .heavy, design: .serif)).tracking(0.5)
                .foregroundStyle(parchment)
                .lineLimit(1).minimumScaleFactor(0.65)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background(maroonDark)
                .overlay(alignment: .bottom) { Rectangle().fill(brass.opacity(0.8)).frame(height: 1) }
            ZStack(alignment: .topTrailing) {
                ZStack {
                    RadialGradient(colors: [maroon, maroonDark], center: .center, startRadius: 4, endRadius: 80)
                    Image(systemName: card.effect.symbol)
                        .font(.system(size: 40, weight: .bold))
                        .foregroundStyle(parchment.opacity(0.85))
                        .shadow(color: .black, radius: 4)
                }
                .frame(height: 92)
                HQBadge(cost: card.hqCost).padding(6)
            }
            Text(card.timing.short)
                .font(.system(size: 8, weight: .heavy, design: .serif)).tracking(0.8)
                .foregroundStyle(brass)
                .padding(.vertical, 3)
                .frame(maxWidth: .infinity)
                .background(Color.black.opacity(0.5))
            Text(card.text)
                .font(.system(size: 10, design: .serif))
                .foregroundStyle(Color(red: 0.18, green: 0.12, blue: 0.08))
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.7)
                .padding(7)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(parchment)
        }
    }
}

/// One compact row per combat card in the sidebar.
struct CombatCardRow: View {
    let card: CombatCard
    let blocker: String?
    let active: Bool          // being aimed or armed
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: card.effect.symbol)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(parchment)
                .frame(width: 28, height: 28)
                .background(RoundedRectangle(cornerRadius: 5).fill(maroon))
            VStack(alignment: .leading, spacing: 1) {
                Text(card.name).font(Palette.title(12)).foregroundStyle(Palette.text).lineLimit(1)
                Text(card.timing.short.capitalized).font(Palette.body(9)).foregroundStyle(Palette.dim).lineLimit(1)
            }
            Spacer(minLength: 2)
            HQBadge(cost: card.hqCost, size: 24)
        }
        .padding(5)
        .background(RoundedRectangle(cornerRadius: 7).fill(active ? brass.opacity(0.25) : maroonDark.opacity(0.75)))
        .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(active ? brass : brass.opacity(blocker == nil ? 0.45 : 0.15),
                                                                 lineWidth: active ? 2 : 1))
        .opacity(blocker == nil || active ? 1 : 0.62)
        .contentShape(Rectangle())
    }
}
