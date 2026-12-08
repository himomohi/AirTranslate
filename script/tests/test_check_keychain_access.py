"""키체인 질의가 APIKeyStoreCache 밖으로 다시 복사되지 않는지 확인한다."""

import importlib.util
from pathlib import Path
import unittest


SCRIPT = Path(__file__).resolve().parents[1] / "check_keychain_access.py"
SPEC = importlib.util.spec_from_file_location("check_keychain_access", SCRIPT)
CHECK = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(CHECK)

# 43f9224 이전 GeminiAPIKeyStore.hasAPIKey: 시작할 때 키 값을 읽어 확인 창을 띄웠다.
INTERACTIVE_STARTUP_READ = """
    static func readAPIKey() throws -> String? {
        var query = baseQuery()
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
"""


class KeychainAccessTests(unittest.TestCase):
    def test_repository_has_one_keychain_owner(self):
        self.assertEqual(CHECK.scan(), [])

    def test_copied_store_query_is_rejected_with_fix(self):
        found = CHECK.violations("GeminiAPIKeyStore.swift", INTERACTIVE_STARTUP_READ)
        self.assertEqual(len(found), 3)
        self.assertIn("APIKeyStoreCache", found[0])


if __name__ == "__main__":
    unittest.main()
