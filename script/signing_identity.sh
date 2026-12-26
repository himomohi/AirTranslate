#!/usr/bin/env bash
set -euo pipefail

MODE="${1:---local}"

# Explicit environment override always wins.
if [[ -n "${CODE_SIGN_IDENTITY:-}" ]]; then
  printf '%s\n' "$CODE_SIGN_IDENTITY"
  exit 0
fi
if [[ -n "${SIGNING_IDENTITY:-}" ]]; then
  printf '%s\n' "$SIGNING_IDENTITY"
  exit 0
fi

identities="$(/usr/bin/security find-identity -v -p codesigning 2>/dev/null || true)"

pick_identity() {
  local pattern="$1"
  printf '%s\n' "$identities" | /usr/bin/awk -F'"' -v pat="$pattern" '$2 ~ pat { print $2; exit }'
}

case "$MODE" in
  --release|release)
    # Public open-source releases only auto-select Developer ID Application certificates.
    # Never silently embed a personal Apple Development email identity into public releases.
    id="$(pick_identity '^Developer ID Application:')"
    printf '%s\n' "${id:--}"
    ;;
  --local|local)
    for pat in '^Developer ID Application:' '^(Apple Development|Mac Developer):' '^AirTranslate Local Signing'; do
      id="$(pick_identity "$pat")"
      if [[ -n "$id" ]]; then
        printf '%s\n' "$id"
        exit 0
      fi
    done
    printf '%s\n' '-'
    ;;
  --help|-h|help)
    echo "usage: $0 [--local|--release]" >&2
    exit 0
    ;;
  *)
    echo "usage: $0 [--local|--release]" >&2
    exit 2
    ;;
esac
