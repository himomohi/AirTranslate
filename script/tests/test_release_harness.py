import re
import subprocess
import tempfile
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "script/release_harness.sh"
WORKFLOW = ROOT / ".github/workflows/release-verify.yml"


class ReleaseHarnessTests(unittest.TestCase):
    def test_usage_and_invalid_modes_have_no_build_side_effects(self):
        with tempfile.TemporaryDirectory() as cwd:
            subprocess.run(["bash", "-n", SCRIPT], check=True, cwd=cwd)
            usage = subprocess.run([SCRIPT, "--help"], check=True, cwd=cwd, text=True, capture_output=True)
            self.assertIn("verify", usage.stdout)
            for args in (["publish"], ["build", "extra"], ["verify", "one", "two"]):
                result = subprocess.run([SCRIPT, *args], cwd=cwd, capture_output=True)
                self.assertEqual(result.returncode, 2)
            self.assertEqual(list(Path(cwd).iterdir()), [])

    def test_stress_filters_exist_in_swift_and_match_ci(self):
        script = SCRIPT.read_text(encoding="utf-8")
        filters = re.findall(r"^  stress_test '([^']+)' '([^']+)'$", script, flags=re.MULTILINE)
        self.assertEqual(len(filters), 2)
        workflow = WORKFLOW.read_text(encoding="utf-8")
        tests = "\n".join(file.read_text(encoding="utf-8") for file in (ROOT / "Tests").rglob("*.swift"))
        for selector, expected in filters:
            self.assertIn(f"--filter '{selector}'", workflow)
            self.assertIn(f"Test run with {expected} passed", workflow)
            for name in selector.split("|"):
                self.assertEqual(len(re.findall(r"\bfunc\s+" + re.escape(name) + r"\(", tests)), 1)

    def test_release_scan_pattern_is_available(self):
        workflow = WORKFLOW.read_text(encoding="utf-8")
        patterns = re.findall(r"^\s*secret_pattern='(.+)'$", workflow, re.MULTILINE)
        self.assertEqual(len(patterns), 1)
        self.assertIn("PRIVATE KEY", patterns[0])
        self.assertIn("OPENAI_API_KEY", patterns[0])


if __name__ == "__main__":
    unittest.main()
