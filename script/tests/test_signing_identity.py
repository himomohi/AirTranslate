import os
import subprocess
import unittest
from pathlib import Path


SCRIPT = Path(__file__).resolve().parents[2] / "script" / "signing_identity.sh"


class SigningIdentityScriptTests(unittest.TestCase):
    def run_script(self, mode, env_extra=None):
        env = os.environ.copy()
        env.pop("CODE_SIGN_IDENTITY", None)
        env.pop("SIGNING_IDENTITY", None)
        if env_extra:
            env.update(env_extra)
        proc = subprocess.run(
            ["bash", str(SCRIPT), mode],
            capture_output=True,
            text=True,
            env=env,
            check=True,
        )
        return proc.stdout.strip()

    def test_explicit_code_sign_identity_override_wins(self):
        self.assertEqual(
            self.run_script("--release", {"CODE_SIGN_IDENTITY": "Developer ID Application: Test (TEAM123)"}),
            "Developer ID Application: Test (TEAM123)",
        )
        self.assertEqual(
            self.run_script("--local", {"SIGNING_IDENTITY": "Custom Local Cert"}),
            "Custom Local Cert",
        )

    def test_release_never_auto_selects_apple_development(self):
        out = self.run_script("--release")
        self.assertFalse(out.startswith("Apple Development:"), f"unexpected release identity: {out}")
        self.assertTrue(out == "-" or out.startswith("Developer ID Application:"))

    def test_local_returns_non_empty_identity_or_adhoc(self):
        out = self.run_script("--local")
        self.assertTrue(len(out) > 0)

    def test_invalid_mode_exits_nonzero(self):
        proc = subprocess.run(["bash", str(SCRIPT), "--bogus"], capture_output=True, text=True)
        self.assertEqual(proc.returncode, 2)


if __name__ == "__main__":
    unittest.main()
