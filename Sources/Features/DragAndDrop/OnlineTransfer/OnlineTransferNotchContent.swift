import SwiftUI

struct OnlineTransferNotchContent: NotchContentProtocol {
    static let activityID = "onlineTransfer.incoming"
    let id = activityID
    let transfer: OnlineTransferService

    var priority: Int { NotchContentPriority.dragAndDrop + 1 }
    var isExpandable: Bool { true }
    var strokeColor: Color { .blue.opacity(0.35) }

    func compactSize(baseWidth: CGFloat, baseHeight: CGFloat) -> CGSize {
        CGSize(width: baseWidth + 100, height: baseHeight)
    }

    func expandedSize(baseWidth: CGFloat, baseHeight: CGFloat) -> CGSize {
        CGSize(width: baseWidth + 240, height: baseHeight + 110)
    }

    @MainActor
    func compactView() -> AnyView {
        AnyView(HStack(spacing: 8) {
            Image(systemName: "arrow.down.doc.fill")
                .foregroundStyle(.blue)
            Text("Входящий файл")
                .font(.system(size: 12, weight: .semibold))
                .lineLimit(1)
        }.foregroundStyle(.white))
    }

    @MainActor
    func expandedView() -> AnyView {
        AnyView(VStack(alignment: .leading, spacing: 12) {
            Label("Входящий файл", systemImage: "arrow.down.doc.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.blue)
            Text(transfer.pendingFileName ?? "Файл")
                .font(.system(size: 13))
                .foregroundStyle(.white)
                .lineLimit(2)
                .truncationMode(.middle)
            HStack {
                Button("Отклонить") { transfer.declinePendingFile() }
                Spacer()
                Button("Принять") { transfer.acceptPendingFile() }
                    .buttonStyle(.borderedProminent)
            }
        }.padding(18))
    }
}
