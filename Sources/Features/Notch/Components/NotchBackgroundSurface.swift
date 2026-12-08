import SwiftUI

struct NotchBackgroundSurface: View {
    let topCornerRadius: CGFloat
    let bottomCornerRadius: CGFloat
    let isDynamicIsland: Bool
    let dynamicIslandCornerRadius: CGFloat
    let strokeColor: Color
    var strokeWidth: CGFloat = 2.0
    var height: CGFloat? = nil
    var baseWidth: CGFloat? = nil
    var baseHeight: CGFloat? = nil
    var liquidGlassEnabled = false
    var liquidGlassTint: Double = 0.45
    
    var body: some View {
        if isDynamicIsland {
            let shape = DynamicIslandShape(cornerRadius: dynamicIslandCornerRadius)
            surface(in: shape)
        } else {
            let shape = NotchShape(topCornerRadius: topCornerRadius, bottomCornerRadius: bottomCornerRadius)
            surface(in: shape)
        }
    }

    @ViewBuilder
    private func surface<S: Shape>(in shape: S) -> some View {
        let isExpanded = (height ?? 0) > (baseHeight ?? 0) + 20
        if liquidGlassEnabled && isExpanded {
            if #available(macOS 26.0, *) {
                Color.clear
                    .glassEffect(.regular.tint(.black.opacity(0.22 + min(max(liquidGlassTint, 0), 1) * 0.65)), in: shape)
                    .contentShape(shape)
                    .overlay { shape.stroke(strokeColor, lineWidth: strokeWidth) }
            } else {
                shape.fill(.ultraThinMaterial)
                    .contentShape(shape)
                    .overlay { shape.stroke(strokeColor, lineWidth: strokeWidth) }
            }
        } else {
            shape.fill(.black)
                .contentShape(shape)
                .overlay { shape.stroke(strokeColor, lineWidth: strokeWidth) }
        }
    }
}
