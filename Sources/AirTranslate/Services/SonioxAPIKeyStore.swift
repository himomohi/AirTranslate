import Foundation
import Security

enum SonioxAPIKeyStore {
    private static let service = "AirTranslate.Soniox"
    private static let account = "SONIOX_API_KEY"
    static let cache = APIKeyStoreCache()

    static func hasAPIKey() -> Bool {
        cache.hasAPIKey(presenceQuery: presenceQuery)
    }

    static func readAPIKey() throws -> String? {
        try cache.readAPIKey(
            readQuery: readQuery,
            makeStatusError: SonioxAPIKeyStoreError.keychainStatus,
            invalidStoredKeyError: SonioxAPIKeyStoreError.invalidStoredKey
        )
    }

    static func saveAPIKey(_ key: String) throws {
        let trimmedKey = try normalizedAPIKey(key)
        try cache.saveAPIKey(
            trimmedKey,
            baseQuery: baseQuery(),
            invalidStoredKeyError: SonioxAPIKeyStoreError.invalidStoredKey,
            makeStatusError: SonioxAPIKeyStoreError.keychainStatus
        )
    }

    static func normalizedAPIKey(_ key: String) throws -> String {
        let trimmedKey = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedKey.isEmpty else { throw SonioxAPIKeyStoreError.emptyKey }
        guard trimmedKey.utf8.allSatisfy({ $0 >= 0x21 && $0 <= 0x7E }) else {
            throw SonioxAPIKeyStoreError.invalidStoredKey
        }
        return trimmedKey
    }

    static func deleteAPIKey() throws {
        try cache.deleteAPIKey(
            baseQuery: baseQuery(),
            makeStatusError: SonioxAPIKeyStoreError.keychainStatus
        )
    }

    #if DEBUG
    static func resetCacheForTesting(operations: APIKeyStoreCache.KeychainOperations = .live) {
        cache.resetForTesting(operations: operations)
    }
    #endif

    static func baseQuery() -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }

    static func readQuery() -> [String: Any] {
        APIKeyStoreCache.nonInteractiveReadQuery(baseQuery: baseQuery())
    }

    static func presenceQuery() -> [String: Any] {
        APIKeyStoreCache.presenceQuery(baseQuery: baseQuery())
    }
}

enum SonioxAPIKeyStoreError: LocalizedError, Equatable {
    case emptyKey
    case invalidStoredKey
    case keychainStatus(OSStatus)

    var errorDescription: String? {
        switch self {
        case .emptyKey, .invalidStoredKey:
            SonioxCopy.keyInvalid
        case let .keychainStatus(status):
            "Soniox Keychain (\(status))"
        }
    }
}
