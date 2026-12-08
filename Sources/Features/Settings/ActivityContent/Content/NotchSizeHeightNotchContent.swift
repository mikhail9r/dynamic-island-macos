import SwiftUI

struct NotchSizeHeightNotchContent: NotchContentProtocol, DynamicIslandCustomizable {
    let id = NotchContentRegistry.NotchSize.height.id
    let settingsViewModel: SettingsViewModel
    
    var priority: Int { NotchContentRegistry.NotchSize.height.priority }
    var strokeColor: Color { .red }
    
    func compactSize(baseWidth: CGFloat, baseHeight: CGFloat) -> CGSize {
        return .init(width: baseWidth + 70, height: baseHeight)
    }
    
    @MainActor
    func compactView() -> AnyView {
        AnyView(NotchSizeHeightNotchView(settingsViewModel: settingsViewModel))
    }
}
