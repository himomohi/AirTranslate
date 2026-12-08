#!/usr/bin/env python3
"""일시정지·재개 가능 조건은 CaptureControlState 한 곳에서만 정한다.

엔진별 isFinishing*/isReconnecting* 플래그를 화면과 세션 저장소에 따로 나열하면
엔진을 추가할 때마다 목록이 어긋났다(6e0ab28 이전 사이드바·메뉴바·앱 메뉴).
"""

from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
STORE = "Sources/AirTranslate/Services/TranslationSessionStore.swift"
OWNER = "Sources/AirTranslate/Support/CaptureControlState.swift"
FLAG_DECLARATION = re.compile(r"\bvar (is(?:Finishing|Reconnecting)\w+)\b")
FLAG_IN_DISABLED = re.compile(r"\.disabled\([^\n]*\bis(?:Finishing|Reconnecting)\w+")
GUARD = re.compile(r"func (pause|resume)\(\) \{\s*\n\s*guard ([^\n]*) else")
EXPECTED_GUARD = {
    "pause": "captureControlState.canPause",
    "resume": "captureControlState.canResume",
}


def store_violations(store_text, owner_text):
    found = []
    for flag in sorted(set(FLAG_DECLARATION.findall(store_text))):
        if not re.search(rf"\b{flag}\b", owner_text):
            found.append(
                f"{OWNER}: {flag} is missing from TranslationSessionStore.captureControlState; "
                "add it to the isFinishing/isReconnecting inputs so every control blocks on it"
            )
    guards = dict(GUARD.findall(store_text))
    for name, expected in EXPECTED_GUARD.items():
        if guards.get(name, "").strip() != expected:
            found.append(
                f"{STORE}: {name}() must start with `guard {expected} else {{ return }}`; "
                "do not restate engine flags outside CaptureControlState"
            )
    return found


def view_violations(path, text):
    return [
        f"{path}:{number}: use session.captureControlState.canTogglePause/canToggleCapture "
        "instead of listing engine isFinishing*/isReconnecting* flags"
        for number, line in enumerate(text.splitlines(), 1)
        if FLAG_IN_DISABLED.search(line)
    ]


def scan(root=ROOT):
    found = store_violations(
        (root / STORE).read_text(encoding="utf-8"),
        (root / OWNER).read_text(encoding="utf-8"),
    )
    for path in sorted((root / "Sources").rglob("*.swift")):
        found += view_violations(path.relative_to(root).as_posix(), path.read_text(encoding="utf-8"))
    return found


def main():
    found = scan()
    for line in found:
        print(line, file=sys.stderr)
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
