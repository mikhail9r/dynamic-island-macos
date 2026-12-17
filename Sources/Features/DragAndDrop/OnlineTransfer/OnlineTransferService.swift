internal import AppKit
import Combine
import CryptoKit
import Foundation

private struct OnlineSessionRegistration: Decodable {
    let code: String
    let recipientToken: String
}

private struct OnlineSessionLookup: Decodable {
    let recipientPublicKey: String
}

private struct OnlineEncryptedTransfer: Codable {
    let senderPublicKey: String
    let sealedPayload: String
}

private struct OnlineFileEnvelope: Codable {
    let fileName: String
    let contents: Data
}

private enum OnlineTransferError: LocalizedError {
    case invalidServer
    case invalidCode
    case invalidKey
    case fileTooLarge
    case unexpectedResponse
    case remote(String)

    var errorDescription: String? {
        switch self {
        case .invalidServer: "Укажите HTTPS-адрес сервера или локальный адрес .local / 127.0.0.1."
        case .invalidCode: "Код получателя должен состоять из шести цифр."
        case .invalidKey: "Не удалось проверить ключ шифрования получателя."
        case .fileTooLarge: "Локальная версия поддерживает файлы до 16 МБ."
        case .unexpectedResponse: "Сервер вернул неожиданный ответ."
        case .remote(let message): message
        }
    }
}

@MainActor
final class OnlineTransferService: ObservableObject {
    @Published private(set) var receivingCode: String?
    @Published private(set) var receivedFileURL: URL?
    @Published private(set) var pendingFileName: String?
    @Published private(set) var status = "Готово к передаче"
    @Published private(set) var isBusy = false

    private var receiverKey: Curve25519.KeyAgreement.PrivateKey?
    private var pendingFile: OnlineFileEnvelope?
    private var recipientToken: String?
    private var receiveTask: Task<Void, Never>?
    private var registrationID: UUID?
    private var relayURL: URL?
    private let maxFileSize = 16 * 1024 * 1024
    private let downloadDirectory: URL?

    init(downloadDirectory: URL? = nil) {
        self.downloadDirectory = downloadDirectory
    }

    static func isValidCode(_ code: String) -> Bool {
        let digits = code.trimmingCharacters(in: .whitespacesAndNewlines).utf8
        return digits.count == 6 && digits.allSatisfy { (48...57).contains($0) }
    }

    func startReceiving(serverAddress: String) async {
        guard !isBusy, pendingFile == nil, receivingCode == nil else { return }
        let id = UUID()
        registrationID = id
        receivedFileURL = nil
        isBusy = true
        defer {
            if registrationID == id {
                registrationID = nil
                isBusy = false
            }
        }
        status = "Создаю код…"
        do {
            let baseURL = try validatedServerURL(serverAddress)
            let key = Curve25519.KeyAgreement.PrivateKey()
            let publicKey = key.publicKey.rawRepresentation.base64EncodedString()
            let body = try JSONSerialization.data(withJSONObject: ["recipientPublicKey": publicKey])
            let (response, _) = try await request(url: baseURL.appendingPathComponent("sessions"), method: "POST", body: body)
            guard registrationID == id else { return }
            try Task.checkCancellation()
            let registration = try JSONDecoder().decode(OnlineSessionRegistration.self, from: response)
            guard registration.code.utf8.count == 6, Self.isValidCode(registration.code),
                  !registration.recipientToken.isEmpty else { throw OnlineTransferError.unexpectedResponse }
            receiverKey = key
            recipientToken = registration.recipientToken
            relayURL = baseURL
            receivingCode = registration.code
            status = "Ожидаю файл по коду \(registration.code)"
            receiveTask = Task { [weak self] in
                await self?.pollForTransfer()
            }
        } catch {
            guard registrationID == id else { return }
            status = error.localizedDescription
        }
    }

    func stopReceiving() {
        if registrationID != nil {
            registrationID = nil
            isBusy = false
        }
        receiveTask?.cancel()
        receiveTask = nil
        receiverKey = nil
        recipientToken = nil
        receivingCode = nil
        status = "Приём остановлен"
    }

    func send(fileURL: URL, code: String, serverAddress: String) async {
        guard !isBusy else { return }
        isBusy = true
        status = "Шифрую файл…"
        do {
            let baseURL = try validatedServerURL(serverAddress)
            let code = code.trimmingCharacters(in: .whitespacesAndNewlines)
            guard Self.isValidCode(code) else { throw OnlineTransferError.invalidCode }
            let attributes = try FileManager.default.attributesOfItem(atPath: fileURL.path)
            guard ((attributes[.size] as? NSNumber)?.intValue ?? 0) <= maxFileSize else {
                throw OnlineTransferError.fileTooLarge
            }
            let lookupURL = baseURL.appendingPathComponent("sessions").appendingPathComponent(code)
            let (lookupData, _) = try await request(url: lookupURL, method: "GET")
            let lookup = try JSONDecoder().decode(OnlineSessionLookup.self, from: lookupData)
            guard let publicData = Data(base64Encoded: lookup.recipientPublicKey), publicData.count == 32 else {
                throw OnlineTransferError.invalidKey
            }
            let recipientPublicKey = try Curve25519.KeyAgreement.PublicKey(rawRepresentation: publicData)
            let senderKey = Curve25519.KeyAgreement.PrivateKey()
            let secret = try senderKey.sharedSecretFromKeyAgreement(with: recipientPublicKey)
            let symmetricKey = deriveKey(secret: secret, code: code)
            let contents = try Data(contentsOf: fileURL)
            guard contents.count <= maxFileSize else { throw OnlineTransferError.fileTooLarge }
            let envelope = OnlineFileEnvelope(fileName: fileURL.lastPathComponent, contents: contents)
            let plaintext = try JSONEncoder().encode(envelope)
            let sealed = try AES.GCM.seal(plaintext, using: symmetricKey)
            guard let combined = sealed.combined else { throw OnlineTransferError.unexpectedResponse }
            let transfer = OnlineEncryptedTransfer(
                senderPublicKey: senderKey.publicKey.rawRepresentation.base64EncodedString(),
                sealedPayload: combined.base64EncodedString()
            )
            let uploadData = try JSONEncoder().encode(transfer)
            guard uploadData.count < 30 * 1024 * 1024 else { throw OnlineTransferError.fileTooLarge }
            status = "Отправляю зашифрованный файл…"
            _ = try await request(url: lookupURL.appendingPathComponent("transfer"), method: "POST", body: uploadData)
            status = "Файл отправлен. Получатель должен подтвердить приём."
        } catch {
            status = error.localizedDescription
        }
        isBusy = false
    }

    private func pollForTransfer() async {
        guard let code = receivingCode, let token = recipientToken,
              let key = receiverKey, let baseURL = relayURL else { return }
        let url = baseURL.appendingPathComponent("sessions").appendingPathComponent(code).appendingPathComponent("transfer")
        while !Task.isCancelled {
            do {
                let (data, _) = try await request(url: url, method: "GET", token: token)
                try Task.checkCancellation()
                if let waiting = try? JSONSerialization.jsonObject(with: data) as? [String: String],
                   waiting["status"] == "waiting" {
                    try await Task.sleep(for: .seconds(2))
                    continue
                }
                let transfer = try JSONDecoder().decode(OnlineEncryptedTransfer.self, from: data)
                guard let senderData = Data(base64Encoded: transfer.senderPublicKey), senderData.count == 32,
                      let sealedData = Data(base64Encoded: transfer.sealedPayload) else {
                    throw OnlineTransferError.invalidKey
                }
                let senderPublicKey = try Curve25519.KeyAgreement.PublicKey(rawRepresentation: senderData)
                let secret = try key.sharedSecretFromKeyAgreement(with: senderPublicKey)
                let sealedBox = try AES.GCM.SealedBox(combined: sealedData)
                let plaintext = try AES.GCM.open(sealedBox, using: deriveKey(secret: secret, code: code))
                let file = try JSONDecoder().decode(OnlineFileEnvelope.self, from: plaintext)
                guard file.contents.count <= maxFileSize else { throw OnlineTransferError.fileTooLarge }
                let safeName = file.fileName
                guard safeName != ".", safeName != "..", !safeName.isEmpty,
                      !safeName.contains("/"), !safeName.contains("\0") else {
                    throw OnlineTransferError.unexpectedResponse
                }
                pendingFile = file
                pendingFileName = safeName
                status = "Входящий файл: \(safeName). Принять или отклонить?"
                receivingCode = nil
                recipientToken = nil
                receiverKey = nil
                return
            } catch {
                guard !Task.isCancelled else { return }
                status = error.localizedDescription
                receivingCode = nil
                recipientToken = nil
                receiverKey = nil
                return
            }
        }
    }

    func acceptPendingFile() {
        guard let file = pendingFile, let safeName = pendingFileName else { return }
        do {
            let downloads = try downloadDirectory ?? FileManager.default.url(
                for: .downloadsDirectory, in: .userDomainMask, appropriateFor: nil, create: true
            ).appendingPathComponent("Island", isDirectory: true)
            try FileManager.default.createDirectory(at: downloads, withIntermediateDirectories: true)
            var destination = downloads.appendingPathComponent(safeName)
            if FileManager.default.fileExists(atPath: destination.path) || safeName.hasPrefix(".") {
                let subdirectory = downloads.appendingPathComponent(UUID().uuidString, isDirectory: true)
                try FileManager.default.createDirectory(at: subdirectory, withIntermediateDirectories: false)
                destination = subdirectory.appendingPathComponent(safeName)
            }
            try file.contents.write(to: destination, options: .withoutOverwriting)
            receivedFileURL = destination
            pendingFile = nil
            pendingFileName = nil
            status = "Получен файл: \(safeName)"
        } catch {
            status = error.localizedDescription
        }
    }

    func declinePendingFile() {
        pendingFile = nil
        pendingFileName = nil
        status = "Входящий файл отклонён"
    }

    private func deriveKey(secret: SharedSecret, code: String) -> SymmetricKey {
        secret.hkdfDerivedSymmetricKey(using: SHA256.self, salt: Data(code.utf8),
            sharedInfo: Data("Island Online Transfer v1".utf8), outputByteCount: 32)
    }

    private func validatedServerURL(_ address: String) throws -> URL {
        guard let url = URL(string: address.trimmingCharacters(in: .whitespacesAndNewlines)),
              let host = url.host,
              url.scheme == "https" || (url.scheme == "http" && (["127.0.0.1", "localhost"].contains(host) || host.hasSuffix(".local"))) else {
            throw OnlineTransferError.invalidServer
        }
        return url
    }

    private func request(url: URL, method: String, body: Data? = nil, token: String? = nil) async throws -> (Data, Int) {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 30
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if body != nil { request.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        if let token { request.setValue(token, forHTTPHeaderField: "X-Recipient-Token") }
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let response = response as? HTTPURLResponse else { throw OnlineTransferError.unexpectedResponse }
        guard (200...299).contains(response.statusCode) else {
            if let message = try? JSONSerialization.jsonObject(with: data) as? [String: String],
               let error = message["error"] { throw OnlineTransferError.remote(error) }
            throw OnlineTransferError.unexpectedResponse
        }
        return (data, response.statusCode)
    }
}
