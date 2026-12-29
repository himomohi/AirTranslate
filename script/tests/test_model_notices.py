"""Keep GitHub credits and bundle notices aligned with the pinned local models."""

import re
import subprocess
import tempfile
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
APP = ROOT / "Sources" / "AirTranslate"
CREDITS = (ROOT / "THIRD_PARTY_NOTICES.md").read_text(encoding="utf-8")
NOTICE = (ROOT / "NOTICE").read_text(encoding="utf-8")


def switch_values(source, property_name):
    """Read each case by name so rearranging Swift cases cannot change the pairing."""
    block = re.search(rf"var {property_name}: String \{{(.*?)\n    \}}", source, re.DOTALL)
    if not block:
        raise AssertionError(f"Missing model property: {property_name}")
    return dict(re.findall(r'case \.(\w+):\s*"([^"]+)"', block.group(1)))


class ModelNoticeTests(unittest.TestCase):
    def test_model_sources_and_revisions(self):
        pins = []
        for filename in ("HyMTTranslationOptions.swift", "CohereTranscribeOptions.swift"):
            source = (APP / "Models" / filename).read_text(encoding="utf-8")
            repos = switch_values(source, "repository")
            revisions = switch_values(source, "revision")
            self.assertTrue(repos, filename)
            self.assertEqual(repos.keys(), revisions.keys(), filename)
            pins.extend((repo, revisions[key]) for key, repo in repos.items())

        gemma = (APP / "Services" / "EmbeddingGemmaModelStore.swift").read_text(encoding="utf-8")
        fields = dict(re.findall(r'static let (repository|revision) = "([^"]+)"', gemma))
        pins.append((fields["repository"], fields["revision"]))
        for repository, revision in pins:
            with self.subTest(repository=repository):
                self.assertRegex(revision, r"^[0-9a-f]{40}$")
                self.assertIn(f"https://huggingface.co/{repository}/tree/{revision}", CREDITS)
                self.assertRegex(NOTICE, re.escape(repository) + r"[^.]{0,64}" + revision)

    def test_native_library_and_adapted_code(self):
        script = (ROOT / "script/build_static_llama.sh").read_text(encoding="utf-8")
        revision = re.search(r"^REVISION=([0-9a-f]{40})$", script, re.MULTILINE)[1]
        tag = re.search(r"--branch (b\d+)", script)[1]
        self.assertIn(f"/download/{tag}/", (ROOT / "Package.swift").read_text(encoding="utf-8"))
        self.assertIn(tag, NOTICE)
        self.assertIn(revision, NOTICE)
        self.assertIn(f"ggml-org/llama.cpp/tree/{revision}", CREDITS)
        for name in ("CohereTranscribePipeline", "EmbeddingGemmaAudioFeatures", "EmbeddingGemmaTranscriber"):
            source = (APP / "Services" / f"{name}.swift").read_text(encoding="utf-8")
            match = re.search(r"Adapted from ([\w./-]+).*?commit[\s/]+([0-9a-f]{8,40})", source, re.DOTALL)
            self.assertIsNotNone(match, name)
            repo, ref = match.groups()
            self.assertIn(repo, NOTICE)
            self.assertIn(ref, NOTICE)
            self.assertIn(f"github.com/{repo}/tree/{ref}", CREDITS)

    def test_credits_are_reachable(self):
        for name in ("README.md", "README.ko.md", "README.ja.md", "README.zh-CN.md"):
            self.assertIn('href="THIRD_PARTY_NOTICES.md"', (ROOT / name).read_text(encoding="utf-8"), name)
        page = (ROOT / "docs/index.html").read_text(encoding="utf-8")
        self.assertIn('href="https://github.com/himomohi/AirTranslate/blob/master/THIRD_PARTY_NOTICES.md"', page)
        self.assertEqual(page.count('"footer.credits":'), 4)
        for target in re.findall(r"\]\(([^)]+)\)", CREDITS):
            if not target.startswith("https://"):
                self.assertTrue((ROOT / target.split("#")[0]).is_file(), target)

    def test_both_builds_install_the_original_license_files(self):
        for path in ("Release/build_open_source_release.sh", "script/embed_local_translation.sh"):
            self.assertIn("install_notices.sh", (ROOT / path).read_text(encoding="utf-8"))
        with tempfile.TemporaryDirectory() as tmp:
            resources = Path(tmp) / "Test App.app" / "Contents" / "Resources"
            subprocess.run(["bash", str(ROOT / "script/install_notices.sh"), str(resources)], check=True)
            originals = {Path(name): ROOT / name for name in ("LICENSE", "NOTICE")}
            for original in (ROOT / "Resources/ThirdParty").glob("*-LICENSE.txt"):
                originals[Path("ThirdParty") / original.name] = original
            self.assertIn(Path("ThirdParty/Hy-MT3-LICENSE.txt"), originals)
            for path, original in originals.items():
                with self.subTest(path=path):
                    self.assertGreater(original.stat().st_size, 0)
                    self.assertEqual((resources / path).read_bytes(), original.read_bytes())


if __name__ == "__main__":
    unittest.main()
