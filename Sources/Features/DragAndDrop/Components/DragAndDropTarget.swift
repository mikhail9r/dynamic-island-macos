import SwiftUI
internal import AppKit

enum DragAndDropTarget: String, Hashable, CaseIterable {
    case airDrop
    case tray

    var title: LocalizedStringKey {
        switch self {
        case .airDrop:
            return "AirDrop"
            
        case .tray:
            return "Tray"
        }
    }

    var color: Color {
        switch self {
        case .airDrop:
            return .blue

        case .tray:
            return .white
        }
    }

    var activityStrokeColor: Color {
        color.opacity(0.3)
    }

    @MainActor
    static let airDropImage: Image = {
        guard let url = Bundle.main.url(forResource: "airdrop.white", withExtension: "png"),
              let image = NSImage(contentsOf: url) else {
            return Image(systemName: "square.and.arrow.up")
        }
        return Image(nsImage: image)
    }()

    @ViewBuilder
    func titleIcon(locale: Locale? = nil) -> some View {
        switch self {
        case .airDrop:
            Text(locale?.dn("notch.dragDrop.airDrop", fallback: "AirDrop") ?? L10n.notch("notch.dragDrop.airDrop", fallback: "AirDrop"))
                .font(.system(size: 12))
                .foregroundStyle(.white)

        case .tray:
            Text(locale?.dn("notch.dragDrop.tray", fallback: "Tray") ?? L10n.notch("notch.dragDrop.tray", fallback: "Tray"))
                .font(.system(size: 12))
                .foregroundStyle(color)
        }
    }

    @MainActor @ViewBuilder
    func icon() -> some View {
        switch self {
        case .airDrop:
            Self.airDropImage
                .resizable()
                .renderingMode(.template)
                .foregroundStyle(color)
                .frame(width: 28, height: 28)

        case .tray:
            Image(systemName: "tray.full.fill")
                .font(.system(size: 22))
                .foregroundStyle(color)
                .frame(width: 28, height: 28)
        }
    }
}
