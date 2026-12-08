import SwiftUI

protocol NotchContentProtocol: DynamicIslandCustomizable {

    var id: String { get }

    var stackID: String { get }

    var priority: Int { get }

    var strokeColor: Color { get }

    var isExpandable: Bool { get }

    var expandsOnTap: Bool { get }

    var isRestorable: Bool { get }

    var usesContentResizeEffect: Bool { get }

    var allowsPressScaleEffect: Bool { get }

    var allowsCompactPressScaleEffect: Bool { get }

    var widgetURL: (@MainActor () -> Void)? { get }

    var windowLink: (@MainActor () -> Void)? { get }

    @MainActor @ViewBuilder func compactView() -> AnyView

    func compactSize(baseWidth: CGFloat, baseHeight: CGFloat) -> CGSize

    func compactCornerRadius(baseRadius: CGFloat) -> (top: CGFloat, bottom: CGFloat)

    @MainActor @ViewBuilder func expandedView() -> AnyView

    func expandedSize(baseWidth: CGFloat, baseHeight: CGFloat) -> CGSize

    func expandedCornerRadius(baseRadius: CGFloat) -> (top: CGFloat, bottom: CGFloat)
}

extension NotchContentProtocol {
    var stackID: String { id }
    var priority: Int { NotchContentPriority.default }
    var strokeColor: Color { .white.opacity(0.2) }
    var isExpandable: Bool { false }
    var expandsOnTap: Bool { isExpandable }
    var isRestorable: Bool { true }
    var usesContentResizeEffect: Bool { true }
    var allowsPressScaleEffect: Bool { true }
    var allowsCompactPressScaleEffect: Bool { allowsPressScaleEffect }

    var widgetURL: (@MainActor () -> Void)? { windowLink }
    var windowLink: (@MainActor () -> Void)? { nil }

    @MainActor
    func expandedView() -> AnyView {
        compactView()
    }

    func compactCornerRadius(baseRadius: CGFloat) -> (top: CGFloat, bottom: CGFloat) {
        (top: baseRadius - 4, bottom: baseRadius)
    }

    func expandedSize(baseWidth: CGFloat, baseHeight: CGFloat) -> CGSize {
        compactSize(baseWidth: baseWidth, baseHeight: baseHeight)
    }

    func expandedCornerRadius(baseRadius: CGFloat) -> (top: CGFloat, bottom: CGFloat) {
        compactCornerRadius(baseRadius: baseRadius)
    }

    func compactDynamicIslandSize(baseWidth: CGFloat, baseHeight: CGFloat) -> CGSize {
        dynamicIslandSize(baseWidth: baseWidth, baseHeight: baseHeight)
    }

    func dynamicIslandSize(baseWidth: CGFloat, baseHeight: CGFloat) -> CGSize {
        compactSize(baseWidth: baseWidth, baseHeight: baseHeight)
    }

    func expandedDynamicIslandSize(baseWidth: CGFloat, baseHeight: CGFloat) -> CGSize {
        let base = expandedSize(baseWidth: baseWidth, baseHeight: baseHeight)
        return CGSize(width: base.width + 40, height: base.height)
    }

    func compactDynamicIslandCornerRadius(baseHeight: CGFloat) -> CGFloat {
        dynamicIslandCornerRadius(baseHeight: baseHeight)
    }

    func dynamicIslandCornerRadius(baseHeight: CGFloat) -> CGFloat {
        baseHeight * 0.5
    }

    func expandedDynamicIslandCornerRadius(baseHeight: CGFloat) -> CGFloat {
        baseHeight * 0.2
    }
}
