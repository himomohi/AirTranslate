"""Check the current download sections against localized release note summaries."""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BASE = "https://github.com/himomohi/AirTranslate/releases"
LOCALES = {"EN": "README.md", "KO": "README.ko.md",
           "JA": "README.ja.md", "ZH-CN": "README.zh-CN.md"}


def check(root, version):
    notes = (root / "Release" / f"GITHUB-RELEASE-{version}.md").read_text(encoding="utf-8")
    archive = f"AirTranslate-{version}.zip"
    zip_url = f"{BASE}/download/v{version}/{archive}"
    if not notes.startswith(f"# AirTranslate {version}\n") or f"]({zip_url})" not in notes:
        raise ValueError("Check release title and ZIP URL")
    for lang, name in LOCALES.items():
        summaries = re.findall(rf"^\*\*{lang}\*\* · (\S.*)$", notes, re.M)
        if len(summaries) != 1:
            raise ValueError(f"{name} needs one {lang} summary in the release notes")
        text = (root / name).read_text(encoding="utf-8")
        sections = [s for s in re.split(r"^## ", text, flags=re.M) if "**v" in s]
        if len(sections) != 1:
            raise ValueError(f"{name} needs one latest release section")
        section = sections[0]
        if re.findall(r"\*\*v([^*]+)\*\*", section) != [version]:
            raise ValueError(f"{name} needs v{version}")
        if section.splitlines().count("> " + summaries[0]) != 1:
            raise ValueError(f"{name} summary differs from release notes")
        links = re.findall(r"\[([^\]]+)\]\((https://[^)]+/releases/[^)]+)\)", section)
        expected = {zip_url: archive, f"{BASE}/tag/v{version}": f"AirTranslate {version}",
                    f"{BASE}/latest/download/AirTranslate.dmg": "AirTranslate.dmg",
                    f"{BASE}/latest/download/AirTranslate.dmg.sha256": "AirTranslate.dmg.sha256"}
        if len(links) != len(expected) or any(
                url not in expected or expected[url] not in label for label, url in links
        ) or len(set(url for _, url in links)) != len(expected):
            raise ValueError(f"{name} has stale or missing download links or labels")
        for path in ("THIRD_PARTY_NOTICES.md", "docs/GETTING-STARTED.md", "docs/hymt-local-translation.md"):
            if f"]({path})" not in text or not (root / path).is_file():
                raise ValueError(f"{name} needs a working link to {path}")


if __name__ == "__main__":
    try:
        check(ROOT, sys.argv[1])
    except (OSError, ValueError) as error:
        sys.exit(str(error))
