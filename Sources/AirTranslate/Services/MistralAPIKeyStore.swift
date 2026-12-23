import Foundation
import Security

enum MistralAPIKeyStore {
    private static let service = "AirTranslate.Mistral"
    private static let account = "MISTRAL_API_KEY"
    static let cache = APIKeyStoreCache()

    static func hasAPIKey() -> Bool {
        cache.hasAPIKey(presenceQuery: presenceQuery)
    }

    static func readAPIKey() throws -> String? {
        try cache.readAPIKey(
            readQuery: readQuery,
            makeStatusError: MistralAPIKeyStoreError.keychainStatus,
            invalidStoredKeyError: MistralAPIKeyStoreError.invalidStoredKey
        )
    }

    static func saveAPIKey(_ key: String) throws {
        let trimmedKey = try normalizedAPIKey(key)
        try cache.saveAPIKey(
            trimmedKey,
            baseQuery: baseQuery(),
            invalidStoredKeyError: MistralAPIKeyStoreError.invalidStoredKey,
            makeStatusError: MistralAPIKeyStoreError.keychainStatus
        )
    }

    static func normalizedAPIKey(_ key: String) throws -> String {
        let trimmedKey = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedKey.isEmpty else { throw MistralAPIKeyStoreError.emptyKey }
        guard trimmedKey.utf8.allSatisfy({ $0 >= 0x21 && $0 <= 0x7E }) else {
            throw MistralAPIKeyStoreError.invalidStoredKey
        }
        return trimmedKey
    }

    static func deleteAPIKey() throws {
        try cache.deleteAPIKey(
            baseQuery: baseQuery(),
            makeStatusError: MistralAPIKeyStoreError.keychainStatus
        )
    }

    #if DEBUG
    static func resetCacheForTesting() {
        cache.resetForTesting()
    }
    #endif

    private static func baseQuery() -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }

    private static func readQuery() -> [String: Any] {
        APIKeyStoreCache.nonInteractiveReadQuery(baseQuery: baseQuery())
    }

    static func presenceQuery() -> [String: Any] {
        APIKeyStoreCache.presenceQuery(baseQuery: baseQuery())
    }
}

enum MistralAPIKeyStoreError: LocalizedError {
    case emptyKey
    case invalidStoredKey
    case keychainStatus(OSStatus)

    var errorDescription: String? {
        switch self {
        case .emptyKey, .invalidStoredKey:
            MistralCopy.keyInvalid
        case let .keychainStatus(status):
            "Mistral Keychain (\(status))"
        }
    }
}
