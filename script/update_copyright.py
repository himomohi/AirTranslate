"""Run annually to refresh the repository NOTICE. Dates use UTC."""
import argparse
from datetime import datetime, timezone
from pathlib import Path
import re


def refresh(path, now, check=False):
    year = now.astimezone(timezone.utc).year
    data = path.read_bytes()
    match = re.match(rb"AirTranslate\nCopyright 2026(?:-([0-9]{4}))? himomohi\n", data)
    if not match:
        raise ValueError("Unexpected AirTranslate NOTICE header")
    end = int(match[1] or b"2026")
    if end < 2026 or year < end or (match[1] and end == 2026):
        raise ValueError("Invalid year or clock rollback")
    if year == end:
        return False
    if not check:
        path.write_bytes(f"AirTranslate\nCopyright 2026-{year} himomohi\n".encode() + data[match.end():])
    return True


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Fail on a stale NOTICE without writing")
    args = parser.parse_args()
    notice = Path(__file__).resolve().parents[1] / "NOTICE"
    if refresh(notice, datetime.now(timezone.utc), args.check) and args.check:
        raise SystemExit("Run python3 script/update_copyright.py and review the NOTICE diff")
