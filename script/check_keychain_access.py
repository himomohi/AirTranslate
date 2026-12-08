#!/usr/bin/env python3
"""키체인 질의는 APIKeyStoreCache 한 곳에서만 만든다.

공급자 키 저장소마다 SecItem 호출을 복사하면 시작 시 키체인 확인 창(43f9224)과
캐싱 수정(05060d7)을 저장소 수만큼 다시 고쳐야 했다.
"""

from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
OWNER = "Sources/AirTranslate/Services/APIKeyStoreCache.swift"
TOKENS = re.compile(
    r"\b(SecItemCopyMatching|SecItemAdd|SecItemUpdate|SecItemDelete|LAContext"
    r"|kSecReturnData|kSecReturnAttributes|kSecMatchLimit"
    r"|kSecUseAuthenticationUI|kSecUseAuthenticationContext)\b"
)
FIX = (
    "build Keychain queries only in APIKeyStoreCache: call "
    "APIKeyStoreCache.nonInteractiveReadQuery(baseQuery:) / "
    "APIKeyStoreCache.presenceQuery(baseQuery:) and route reads, saves and "
    "deletes through an APIKeyStoreCache instance"
)


def violations(path, text):
    found = []
    for number, line in enumerate(text.splitlines(), 1):
        code = line.split("//", 1)[0]
        match = TOKENS.search(code)
        if match:
            found.append(f"{path}:{number}: {match.group(1)}: {FIX}")
    return found


def scan(root=ROOT):
    found = []
    for path in sorted((root / "Sources").rglob("*.swift")):
        relative = path.relative_to(root).as_posix()
        if relative != OWNER:
            found += violations(relative, path.read_text(encoding="utf-8"))
    return found


def main():
    found = scan()
    for line in found:
        print(line, file=sys.stderr)
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
