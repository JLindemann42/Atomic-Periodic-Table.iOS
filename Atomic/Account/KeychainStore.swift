import AtomicCore
import Foundation
import Security

/// Keeps what is needed to stay signed in in the keychain, on this device only.
struct KeychainStore: AccountKeyStore {
    private static let place: [CFString: Any] = [
        kSecClass: kSecClassGenericPassword,
        kSecAttrService: "com.jlindemann.science.account",
        kSecAttrAccount: "firebase",
        // On a Mac the app's own keychain, as on a phone, and not the one that other apps can ask for.
        kSecUseDataProtectionKeychain: true,
    ]

    func read() -> AccountKey? {
        var query = Self.place
        query[kSecReturnData] = true
        var found: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &found) == errSecSuccess, let data = found as? Data else { return nil }
        return try? JSONDecoder().decode(AccountKey.self, from: data)
    }

    func write(_ key: AccountKey?) {
        guard let key, let data = try? JSONEncoder().encode(key) else {
            SecItemDelete(Self.place as CFDictionary)
            return
        }
        // Syncing also happens while the screen is locked, just after the app was left.
        let values: [CFString: Any] = [kSecValueData: data, kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
        if SecItemUpdate(Self.place as CFDictionary, values as CFDictionary) == errSecItemNotFound {
            SecItemAdd(Self.place.merging(values) { _, new in new } as CFDictionary, nil)
        }
    }
}
