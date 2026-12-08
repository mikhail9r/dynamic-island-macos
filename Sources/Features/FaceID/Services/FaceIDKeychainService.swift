import Foundation
import Security
import OpenDirectory

enum FaceIDKeychainService {
    private static let serviceName = "dev.kett.dynamicisland.FaceID"
    private static let accountName = NSUserName()

    static func verifyPassword(_ password: String) -> Bool {
        guard !password.isEmpty else { return false }
        do {
            let session = ODSession.default()
            let node = try ODNode(session: session, type: ODNodeType(kODNodeTypeLocalNodes))
            let record = try node.record(withRecordType: kODRecordTypeUsers, name: NSUserName(), attributes: nil)
            try record.verifyPassword(password)
            return true
        } catch {
            return false
        }
    }

    static func deletePassword() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName,
            kSecAttrAccount as String: accountName
        ]
        SecItemDelete(query as CFDictionary)
    }

}
