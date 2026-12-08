import SwiftUI
internal import AppKit

struct AnimateImage: View {
    let name: String
    var loopMode: Int = 0
    var backgroundBehavior: Int = 0

    @StateValue private var appeared = false

    private var symbol: String {
        switch name {
        case "welcome": return "hand.wave.fill"
        case "confirm": return "checkmark.seal.fill"
        case "star": return "star.fill"
        case "telegram": return "paperplane.fill"
        case "money": return "rublesign.circle.fill"
        default: return "sparkles"
        }
    }

    private var tint: Color {
        switch name {
        case "confirm": return .green
        case "star": return .yellow
        case "telegram", "money": return .blue
        default: return .purple
        }
    }

    var body: some View {
        ZStack {
            Circle()
                .fill(tint.opacity(0.14))
            Image(systemName: symbol)
                .font(.system(size: 34, weight: .medium))
                .foregroundStyle(tint)
                .scaleEffect(appeared ? 1 : 0.5)
                .opacity(appeared ? 1 : 0)
                .rotationEffect(.degrees(appeared ? 0 : -12))
        }
        .animation(.spring(response: 0.5, dampingFraction: 0.72), value: appeared)
        .onAppear { appeared = true }
        .accessibilityHidden(true)
    }
}
