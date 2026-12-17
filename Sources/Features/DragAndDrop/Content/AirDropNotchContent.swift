import SwiftUI

enum AirDropEvent: Equatable {
    case dragStarted
    case dragEnded
    case dropped
}

struct AirDropNotchContent: NotchContentProtocol, DynamicIslandCustomizable {
    let id = NotchContentRegistry.DragAndDrop.airDrop.id
    
    let airDropViewModel: AirDropNotchViewModel
    let settingsViewModel: SettingsViewModel

    var priority: Int { NotchContentRegistry.DragAndDrop.airDrop.priority }

    var strokeColor: Color {
        DragAndDropTarget.airDrop.activityStrokeColor
    }
    
    func compactCornerRadius(baseRadius: CGFloat) -> (top: CGFloat, bottom: CGFloat) {
        return (top: 24, bottom: 40)
    }
    
    func compactSize(baseWidth: CGFloat, baseHeight: CGFloat) -> CGSize {
        DragAndDropActivityMode.airDrop.dropSize(baseWidth: baseWidth, baseHeight: baseHeight)
    }
    
    func dynamicIslandCornerRadius(baseHeight: CGFloat) -> CGFloat {
        baseHeight * 0.22
    }
    
    @MainActor
    func compactView() -> AnyView {
        AnyView(
            AirDropNotchView(
                airDropViewModel: airDropViewModel
            )
        )
    }
}
