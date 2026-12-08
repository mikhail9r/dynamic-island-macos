import SwiftUI

struct SettingsSidebarRow: View {
    let title: String
    let systemImage: String?
    let imageName: String?
    let tint: Color
    let iconColor: Color
    let stroke: Bool
    let showBadge: Bool

    init(title: String, systemImage: String, tint: Color, iconColor: Color = .white, stroke: Bool = false, showBadge: Bool = false) {
        self.title = title
        self.systemImage = systemImage
        self.imageName = nil
        self.tint = tint
        self.iconColor = iconColor
        self.stroke = stroke
        self.showBadge = showBadge
    }

    init(title: String, imageName: String, tint: Color, iconColor: Color = .white, stroke: Bool = false, showBadge: Bool = false) {
        self.title = title
        self.systemImage = nil
        self.imageName = imageName
        self.tint = tint
        self.iconColor = iconColor
        self.stroke = stroke
        self.showBadge = showBadge
    }

    var body: some View {
        HStack(spacing: 9) {
            SettingsIconBadge(
                systemImage: systemImage ?? SettingsIconBadge.fallbackSymbol(for: imageName ?? ""),
                tint: Color.white.opacity(0.10),
                size: 28,
                iconColor: .white.opacity(0.88),
                iconSize: 14,
                cornerRadius: 8
            )
            .frame(width: 28, height: 28)
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(.white.opacity(0.16), lineWidth: 0.5)
            }
            .shadow(color: .black.opacity(0.14), radius: 2, y: 1)

            Text(title)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.9))
                .lineLimit(1)

            Spacer(minLength: 0)

            if showBadge {
                Circle()
                    .fill(.red)
                    .frame(width: 6, height: 6)
            }
        }
        .frame(height: 38)
        .contentShape(Rectangle())
    }
}
