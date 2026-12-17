import SwiftUI
import Combine
internal import AppKit
import UniformTypeIdentifiers

struct NotchView: View {
    let notchEventCoordinator: NotchEventCoordinator
    
    @ObservedObject var notchViewModel: NotchViewModel
    @ObservedObject var airDropViewModel: AirDropNotchViewModel
    @ObservedObject var airDropController: NotchAirDropController
    @ObservedObject var settingsViewModel: SettingsViewModel
    
    @Environment(\.openWindow) private var openWindow
    
    var body: some View {
        NotchInteractiveBodyView(
            notchViewModel: notchViewModel,
            settingsViewModel: settingsViewModel
        )
        .environment(\.notchScale, notchViewModel.notchModel.scale)
        .environment(\.locale, settingsViewModel.application.notchLanguage.effectiveNotchLanguage.locale)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .overlay(alignment: .top) {
            NotchDragAndDropDestinationOverlay(
                airDropViewModel: airDropViewModel,
                airDropController: airDropController,
                settings: settingsViewModel.mediaAndFiles,
                baseWidth: notchViewModel.notchModel.baseWidth,
                baseHeight: notchViewModel.notchModel.baseHeight,
                topOffset: notchViewModel.isDynamicIsland ? 9 : 1
            )
        }
        .onChange(of: notchViewModel.displayedContent?.id) {
            notchViewModel.handleStrokeVisibility()
        }
        .onChange(of: settingsViewModel.application.notchWidth) { _, _ in
            notchViewModel.updateDimensions()
        }
        .onChange(of: settingsViewModel.application.notchHeight) { _, _ in
            notchViewModel.updateDimensions()
        }
    }
}
