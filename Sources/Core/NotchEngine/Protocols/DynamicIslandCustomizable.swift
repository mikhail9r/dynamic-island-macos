import Foundation

protocol DynamicIslandCustomizable {

    func compactDynamicIslandSize(baseWidth: CGFloat, baseHeight: CGFloat) -> CGSize

    func expandedDynamicIslandSize(baseWidth: CGFloat, baseHeight: CGFloat) -> CGSize

    func compactDynamicIslandCornerRadius(baseHeight: CGFloat) -> CGFloat

    func expandedDynamicIslandCornerRadius(baseHeight: CGFloat) -> CGFloat

    func dynamicIslandSize(baseWidth: CGFloat, baseHeight: CGFloat) -> CGSize
    func dynamicIslandCornerRadius(baseHeight: CGFloat) -> CGFloat
}

extension DynamicIslandCustomizable where Self: NotchContentProtocol {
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
