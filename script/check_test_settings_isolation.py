#!/usr/bin/env python3
"""테스트가 실제 앱 설정(UserDefaults.standard)을 공유하지 않게 한다.

기본 인자로 만든 TranslationSessionStore는 UserDefaults.standard를 읽고 쓴다.
테스트끼리 설정이 새어 346ac66, 6f40bd9에서 고쳤고 CI에 반복 실행 단계가 생겼다.
기존 사용처는 기준선으로 묶고, 새로 늘어나면 실패한다.
"""

from collections import Counter
import json
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
BASELINE = Path(__file__).resolve().with_name("test_settings_isolation_baseline.json")
STORE_CALL = re.compile(r"\bTranslationSessionStore\(")
STANDARD = re.compile(r"\bUserDefaults\.standard\b(?!\.removePersistentDomain)")
FIX = (
    "pass settingsDefaults: UserDefaults(suiteName: \"<Suite>.\\(UUID().uuidString)\")! "
    "and remove its persistent domain in defer (see "
    "TranslationSessionStoreLanguageCandidateTests.restoredGeminiTranscriptionPreservesFloatingCaptionPreference)"
)


def call_arguments(text, start):
    depth, index = 1, start
    while depth and index < len(text):
        depth += {"(": 1, ")": -1}.get(text[index], 0)
        index += 1
    return text[start:index - 1]


def shared_settings_uses(text):
    count = len(STANDARD.findall(text))
    for match in STORE_CALL.finditer(text):
        if "settingsDefaults:" not in call_arguments(text, match.end()):
            count += 1
    return count


def counts(root=ROOT):
    found = Counter()
    for path in sorted((root / "Tests").rglob("*.swift")):
        uses = shared_settings_uses(path.read_text(encoding="utf-8"))
        if uses:
            found[path.relative_to(root).as_posix()] = uses
    return found


def compare(current, baseline):
    problems = []
    for path in sorted(set(current) | set(baseline)):
        now, allowed = current.get(path, 0), baseline.get(path, 0)
        if now > allowed:
            problems.append(f"{path}: {now} shared-settings uses (baseline {allowed}): {FIX}")
        elif now < allowed:
            problems.append(f"{path}: now {now} shared-settings uses; lower its entry in {BASELINE.name} to {now}")
    return problems


def main():
    if sys.argv[1:] == ["--write-baseline"]:
        BASELINE.write_text(json.dumps(dict(sorted(counts().items())), indent=2) + "\n", encoding="utf-8")
        return 0
    problems = compare(counts(), json.loads(BASELINE.read_text(encoding="utf-8")))
    for line in problems:
        print(line, file=sys.stderr)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
