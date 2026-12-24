#!/usr/bin/env python3
from __future__ import annotations

import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "check_arabic.py"
sys.path.insert(0, str(SCRIPT.parent))

from check_arabic import problem  # noqa: E402


def unit(value: str, state: str = "translated") -> dict:
    return {"stringUnit": {"state": state, "value": value}}


def entry(arabic: dict | None, english: str | None = None, **fields: object) -> dict:
    localizations = {}
    if arabic is not None:
        localizations["ar"] = arabic
    if english is not None:
        localizations["en"] = unit(english)
    return {"localizations": localizations, **fields}


class ArabicTests(unittest.TestCase):
    def test_accepts_reviewed_arabic(self) -> None:
        self.assertIsNone(problem("Settings", entry(unit("الإعدادات")), set()))

    def test_reports_each_kind_of_gap(self) -> None:
        cases = (
            (entry(None), "missing"),
            (entry(unit(" ")), "missing"),
            (entry(unit("Settings")), "still English"),
            (entry(unit("App settings"), english="App settings"), "still English"),
            (entry(unit("الإعدادات", state="needs_review")), "not reviewed"),
        )
        for value, reason in cases:
            with self.subTest(reason=reason):
                self.assertEqual(problem("Settings", value, set()), reason)

    def test_checks_every_plural_form(self) -> None:
        forms = {"one": unit("يوم"), "other": unit("%lld days")}
        english = {"variations": {"plural": {"one": unit("%lld day"), "other": unit("%lld days")}}}
        value = {"localizations": {"en": english, "ar": {"variations": {"plural": forms}}}}
        self.assertEqual(problem("days", value, set()), "still English")

    def test_skips_what_needs_no_translation(self) -> None:
        self.assertIsNone(problem("Old", entry(None, extractionState="stale"), set()))
        self.assertIsNone(problem("Brand", entry(None, shouldTranslate=False), set()))
        self.assertIsNone(problem("GitHub", entry(unit("GitHub")), {"GitHub"}))
        for symbols in ("", "%@", "(%lld%%)", " – %1$lld", "%.0f"):
            with self.subTest(symbols=symbols):
                self.assertIsNone(problem(symbols, entry(unit(symbols)), set()))
        self.assertEqual(problem("%.1fs", entry(unit("%.1fs")), set()), "still English")

    def test_only_strict_mode_fails(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            catalog = Path(folder) / "Test.xcstrings"
            summary = Path(folder) / "summary.md"
            catalog.write_text(json.dumps({"strings": {"Settings": entry(None)}}), encoding="utf-8")
            command = [sys.executable, str(SCRIPT), str(catalog)]
            env = {**os.environ, "GITHUB_STEP_SUMMARY": str(summary)}
            report = subprocess.run(command, env=env, capture_output=True, text=True)
            strict = subprocess.run([*command, "--strict"], env=env, capture_output=True, text=True)
            self.assertEqual((report.returncode, strict.returncode), (0, 1))
            self.assertIn("| Settings | missing |", summary.read_text(encoding="utf-8"))


if __name__ == "__main__":
    unittest.main()
