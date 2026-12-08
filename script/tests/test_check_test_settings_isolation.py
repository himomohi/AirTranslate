"""테스트가 UserDefaults.standard를 새로 공유하면 실패하는지 확인한다."""

import importlib.util
from pathlib import Path
import unittest


SCRIPT = Path(__file__).resolve().parents[1] / "check_test_settings_isolation.py"
SPEC = importlib.util.spec_from_file_location("check_test_settings_isolation", SCRIPT)
CHECK = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(CHECK)

# 346ac66 이전 restoredGeminiTranscriptionPreservesFloatingCaptionPreference 본문.
SHARED_SETTINGS_TEST = """
        StandardUserDefaultsTestLock.shared.withLock {
            let defaults = UserDefaults.standard
            defaults.set(GeminiTranslationModel.gemini35TranscribeLive.rawValue, forKey: "geminiTranslationModelID")
            let session = TranslationSessionStore(modelAvailabilityProvider: { _, _ in [:] })
            #expect(session.isUsingGeminiTranscriptionMode)
        }
"""

ISOLATED_SETTINGS_TEST = """
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { UserDefaults.standard.removePersistentDomain(forName: suiteName) }
        let session = TranslationSessionStore(
            modelAvailabilityProvider: { _, _ in [:] },
            settingsDefaults: defaults
        )
"""


class TestSettingsIsolationTests(unittest.TestCase):
    def test_repository_matches_baseline(self):
        self.assertEqual(CHECK.main(), 0)

    def test_pre_346ac66_shared_settings_test_counts_twice(self):
        self.assertEqual(CHECK.shared_settings_uses(SHARED_SETTINGS_TEST), 2)

    def test_isolated_settings_test_is_clean(self):
        self.assertEqual(CHECK.shared_settings_uses(ISOLATED_SETTINGS_TEST), 0)

    def test_new_use_fails_and_names_fix(self):
        problems = CHECK.compare({"Tests/New.swift": 1}, {})
        self.assertEqual(len(problems), 1)
        self.assertIn("settingsDefaults:", problems[0])

    def test_removed_use_asks_to_lower_baseline(self):
        problems = CHECK.compare({}, {"Tests/Old.swift": 1})
        self.assertIn("lower its entry", problems[0])


if __name__ == "__main__":
    unittest.main()
