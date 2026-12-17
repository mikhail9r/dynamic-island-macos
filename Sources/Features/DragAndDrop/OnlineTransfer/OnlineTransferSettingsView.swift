internal import AppKit
import SwiftUI

struct OnlineTransferSettingsView: View {
    @ObservedObject var transfer: OnlineTransferService
    @AppStorage("settings.onlineTransfer.serverAddress") private var serverAddress = "http://127.0.0.1:8765"
    @StateValue private var recipientCode = ""
    @StateValue private var selectedFile: URL?

    var body: some View {
        SettingsCard(title: "Онлайн-передача Mac ↔ Mac") {
            VStack(alignment: .leading, spacing: 14) {
                Text("Запустите Scripts/online_relay.py. Для двух Mac в одной сети укажите на обоих адрес сервера вида http://имя-mac.local:8765.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField("Адрес сервера", text: $serverAddress)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("settings.onlineTransfer.serverAddress")
                Divider()
                HStack {
                    Label("Получить файл", systemImage: "arrow.down.doc")
                    Spacer()
                    if transfer.receivingCode == nil {
                        Button("Создать код") {
                            Task { await transfer.startReceiving(serverAddress: serverAddress) }
                        }
                        .disabled(transfer.isBusy || transfer.pendingFileName != nil)
                    } else {
                        Button("Остановить") { transfer.stopReceiving() }
                    }
                }
                if let code = transfer.receivingCode {
                    Text(code)
                        .font(.system(size: 28, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .textSelection(.enabled)
                        .accessibilityIdentifier("settings.onlineTransfer.receivingCode")
                }
                Divider()
                HStack {
                    Label("Отправить файл", systemImage: "arrow.up.doc")
                        .fixedSize()
                    Spacer()
                    Button(selectedFile?.lastPathComponent ?? "Выбрать файл") { chooseFile() }
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                HStack {
                    TextField("Шестизначный код получателя", text: $recipientCode)
                        .textFieldStyle(.roundedBorder)
                    Button("Отправить") {
                        guard let selectedFile else { return }
                        Task { await transfer.send(fileURL: selectedFile, code: recipientCode, serverAddress: serverAddress) }
                    }
                    .disabled(selectedFile == nil || !OnlineTransferService.isValidCode(recipientCode) || transfer.isBusy)
                }
                if let pendingFileName = transfer.pendingFileName {
                    HStack {
                        Label(pendingFileName, systemImage: "doc")
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer()
                        Button("Отклонить") { transfer.declinePendingFile() }
                        Button("Принять") { transfer.acceptPendingFile() }
                            .buttonStyle(.borderedProminent)
                    }
                }
                Text(transfer.status)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                if let received = transfer.receivedFileURL {
                    Button("Показать в Finder") {
                        NSWorkspace.shared.activateFileViewerSelecting([received])
                    }
                }
            }
        }
    }

    private func chooseFile() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK { selectedFile = panel.url }
    }
}
