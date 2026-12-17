import SwiftUI

struct AirDropTransferProgressRingView: View {
    let progress: Double
    var size: CGFloat = 26
    var lineWidth: CGFloat = 2.5
    var ringColor: Color = .blue

    var body: some View {
        Group {
            if progress > 0 {
                ZStack {
                    Circle().stroke(Color.white.opacity(0.18), lineWidth: lineWidth)
                    Circle()
                        .trim(from: 0, to: CGFloat(min(1, progress)))
                        .stroke(ringColor, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(.easeInOut(duration: 0.25), value: progress)
                }
            } else {
                ProgressView()
                    .controlSize(size < 26 ? .small : .regular)
                    .accessibilityLabel("Ожидание AirDrop")
            }
        }
        .frame(width: size, height: size)
    }
}
