import SwiftUI

enum DragAndDropActivityMode: String, CaseIterable {
    case airDrop
    case tray
    case combined

    var title: LocalizedStringKey {
        switch self {
        case .airDrop:
            return "settings.drop.dragAndDropActivityMode.airDrop"
        case .tray:
            return "settings.drop.dragAndDropActivityMode.tray"
        case .combined:
            return "settings.drop.dragAndDropActivityMode.both"
        }
    }

    var targets: [DragAndDropTarget] {
        switch self {
        case .airDrop:
            return [.airDrop]
        case .tray:
            return [.tray]
        case .combined:
            return [.airDrop, .tray]
        }
    }

    var showsAirDrop: Bool {
        targets.contains(.airDrop)
    }

    var showsTray: Bool {
        targets.contains(.tray)
    }

    func enabledMode(airDrop: Bool, tray: Bool) -> Self? {
        switch (showsAirDrop && airDrop, showsTray && tray) {
        case (true, true): .combined
        case (true, false): .airDrop
        case (false, true): .tray
        case (false, false): nil
        }
    }

    func dropSize(baseWidth: CGFloat, baseHeight: CGFloat) -> CGSize {
        CGSize(width: baseWidth + (self == .combined ? 200 : 80), height: baseHeight + 110)
    }

    func target(at point: CGPoint, in bounds: CGRect) -> DragAndDropTarget? {
        guard bounds.contains(point) else { return nil }
        switch self {
        case .airDrop: return .airDrop
        case .tray: return .tray
        case .combined: return point.x < bounds.midX - 6 ? .airDrop : .tray
        }
    }

    static func resolved(_ rawValue: String?) -> DragAndDropActivityMode {
        switch rawValue {
        case DragAndDropActivityMode.tray.rawValue:
            return .tray
        case DragAndDropActivityMode.combined.rawValue:
            return .combined
        default:
            return .combined
        }
    }
}
