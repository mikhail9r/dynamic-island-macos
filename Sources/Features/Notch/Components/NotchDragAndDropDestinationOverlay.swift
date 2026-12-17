import SwiftUI

struct NotchDragAndDropDestinationOverlay: View {
    @ObservedObject var airDropViewModel: AirDropNotchViewModel
    @ObservedObject var airDropController: NotchAirDropController
    @ObservedObject var settings: MediaAndFilesSettingsStore
    let baseWidth: CGFloat
    let baseHeight: CGFloat
    let topOffset: CGFloat

    var body: some View {
        if let mode = settings.enabledDropMode {
            let size = mode.dropSize(baseWidth: baseWidth, baseHeight: baseHeight)
            DragAndDropDestinationView(
                isTargeted: $airDropController.isTargeted,
                targetedDropTarget: Binding(
                    get: { airDropViewModel.targetedDropTarget },
                    set: { airDropViewModel.setTargetedDropTarget($0) }
                ),
                mode: mode,
                onDropPasteboard: { target, pasteboard in
                    guard settings.enabledDropMode?.targets.contains(target) == true else { return false }
                    switch target {
                    case .airDrop:
                        return airDropController.handlePasteboardDrop(pasteboard)
                    case .tray:
                        return airDropController.handleTrayDrop(pasteboard, mode: settings.fileTrayUsageMode)
                    }
                }
            )
            .frame(width: size.width, height: size.height + topOffset)
            .transaction { $0.animation = nil }
            .onDisappear { airDropController.resetTargetState() }
        }
    }
}
