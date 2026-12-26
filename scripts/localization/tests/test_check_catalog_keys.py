#!/usr/bin/env python3
from __future__ import annotations

import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "check_catalog_keys.py"


class CatalogKeysTests(unittest.TestCase):
    def setUp(self) -> None:
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        self.catalog = self.root / "Localizable.xcstrings"
        self.catalog.write_text(json.dumps({"strings": {"Known": {}}}))

    def extract(self, target: str, *keys: str, source_exists: bool = True) -> None:
        source = self.root / f"{target}-{'-'.join(keys)}.swift"
        if source_exists:
            source.touch()
        folder = self.root / "boringNotch.build" / "Release" / f"{target}.build"
        folder.mkdir(parents=True, exist_ok=True)
        tables = {"Localizable": [{"key": key} for key in keys]}
        (folder / f"{source.stem}.stringsdata").write_text(json.dumps({"source": str(source), "tables": tables}))

    def run_check(self) -> subprocess.CompletedProcess[str]:
        command = [sys.executable, str(SCRIPT), str(self.root), "--catalog", str(self.catalog)]
        return subprocess.run(command, capture_output=True, text=True)

    def test_passes_when_the_catalog_has_every_string(self) -> None:
        self.extract("boringNotch", "Known")
        self.assertEqual(self.run_check().returncode, 0)

    def test_fails_and_names_a_missing_string(self) -> None:
        self.extract("boringNotch", "Known", "New thing")
        result = self.run_check()
        self.assertEqual(result.returncode, 1)
        self.assertIn("New thing", result.stdout)

    def test_ignores_the_helper_and_removed_files(self) -> None:
        self.extract("boringNotch", "Known")
        self.extract("BoringNotchXPCHelper", "Helper text")
        self.extract("boringNotch", "Old text", source_exists=False)
        self.assertEqual(self.run_check().returncode, 0)

    def test_fails_without_a_build(self) -> None:
        self.assertEqual(self.run_check().returncode, 2)


if __name__ == "__main__":
    unittest.main()
