"""일시정지·재개 조건이 CaptureControlState 밖에서 다시 나열되지 않는지 확인한다."""

import importlib.util
from pathlib import Path
import unittest


SCRIPT = Path(__file__).resolve().parents[1] / "check_capture_control_state.py"
SPEC = importlib.util.spec_from_file_location("check_capture_control_state", SCRIPT)
CHECK = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(CHECK)

# 6e0ab28 이전 SidebarView.pauseButton: Azure 종료와 Nari·Grok 재연결을 빠뜨렸다.
DRIFTED_SIDEBAR = (
    "        .disabled(!session.isRunning || session.isFinishingQwenTranslation"
    " || session.isReconnectingQwenTranslation || session.isFinishingNariSTT"
    " || session.isFinishingGrokSTT)\n"
)

STORE = """
    var isFinishingHyMT = false
    var isFinishingCohere = false
    func pause() {
        guard isRunning, !isPaused, !isFinishingHyMT else { return }
    }
    func resume() {
        guard captureControlState.canResume else { return }
    }
"""


class CaptureControlStateTests(unittest.TestCase):
    def test_repository_has_one_pause_resume_owner(self):
        self.assertEqual(CHECK.scan(), [])

    def test_view_listing_engine_flags_is_rejected(self):
        found = CHECK.view_violations("SidebarView.swift", DRIFTED_SIDEBAR)
        self.assertEqual(len(found), 1)
        self.assertIn("captureControlState", found[0])

    def test_restated_guard_and_unlisted_engine_are_rejected(self):
        found = CHECK.store_violations(STORE, "isFinishing: isFinishingHyMT")
        self.assertEqual(len(found), 2)
        self.assertIn("isFinishingCohere", found[0])
        self.assertIn("pause()", found[1])


if __name__ == "__main__":
    unittest.main()
