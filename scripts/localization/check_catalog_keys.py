#!/usr/bin/env python3
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CATALOG = ROOT / "boringNotch" / "Localizable.xcstrings"


def used_keys(derived_data: Path) -> dict[str, str]:
    keys: dict[str, str] = {}
    for file in derived_data.rglob("boringNotch.build/**/*.stringsdata"):
        if "BoringNotchXPCHelper.build" in file.parts:
            continue
        data = json.loads(file.read_text(encoding="utf-8"))
        source = Path(data.get("source", ""))
        if not source.exists():
            continue
        for entry in data.get("tables", {}).get("Localizable", []):
            keys.setdefault(entry["key"], source.name)
    return keys


def main() -> int:
    parser = argparse.ArgumentParser(description="Fail when the built app uses a string its catalog does not have.")
    parser.add_argument("derived_data", type=Path, help="derived data of a finished build")
    parser.add_argument("--catalog", type=Path, default=CATALOG)
    args = parser.parse_args()

    used = used_keys(args.derived_data)
    if not used:
        print("error: no extracted strings found, build the app first", file=sys.stderr)
        return 2
    known = json.loads(args.catalog.read_text(encoding="utf-8"))["strings"]
    missing = sorted(key for key in used if key not in known)
    print(f"Strings used: {len(used)}, missing from the catalog: {len(missing)}")
    for key in missing:
        print(f"{used[key]}: {key}")
    return 1 if missing else 0


if __name__ == "__main__":
    raise SystemExit(main())
