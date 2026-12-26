#!/usr/bin/env python3
from __future__ import annotations

import sys
import unittest
from datetime import datetime, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from provisioning import APP_ID, FOCUS, TEAM, problems, with_focus  # noqa: E402

ID = "TEAM123456.io.example.app"
SIGNED = {FOCUS: True, APP_ID: ID, TEAM: "TEAM123456", "com.apple.security.app-sandbox": True}
PROFILE = {
    "Entitlements": {FOCUS: True, APP_ID: ID, TEAM: "TEAM123456"},
    "TeamIdentifier": ["TEAM123456"],
    "ProvisionsAllDevices": True,
    "DeveloperCertificates": [b"other", b"certificate"],
    "ExpirationDate": datetime(2044, 12, 20),
}


def check(signed: dict = SIGNED, profile: dict | None = PROFILE, needs_focus: bool = True, **changes) -> list[str]:
    values = {"certificate": b"certificate", "now": datetime(2026, 12, 27, tzinfo=timezone.utc), **changes}
    return problems(signed, profile, team="TEAM123456", bundle="io.example.app", needs_focus=needs_focus, **values)


class ProvisioningTests(unittest.TestCase):
    def test_accepts_a_matching_profile(self) -> None:
        self.assertEqual(check(), [])

    def test_adds_what_the_profile_allows_and_keeps_the_rest(self) -> None:
        sandbox = {"com.apple.security.app-sandbox": True}
        self.assertEqual(with_focus(sandbox, PROFILE), SIGNED)
        self.assertEqual(sandbox, {"com.apple.security.app-sandbox": True})

    def test_accepts_a_build_without_focus(self) -> None:
        self.assertEqual(check({"com.apple.security.app-sandbox": True}, None, needs_focus=False), [])

    def test_a_build_without_focus_has_neither_part(self) -> None:
        self.assertIn("asks for the Focus entitlement", check({FOCUS: True}, None, needs_focus=False)[0])
        self.assertIn("should have none", check({}, PROFILE, needs_focus=False)[0])

    def test_needs_both_parts(self) -> None:
        self.assertEqual(check({**SIGNED, FOCUS: False}), ["The Focus entitlement is missing"])
        self.assertEqual(check(profile=None), ["The provisioning profile is missing"])

    def test_rejects_a_signature_for_another_app_or_team(self) -> None:
        for key in (APP_ID, TEAM):
            with self.subTest(key=key):
                self.assertEqual(len(check({**SIGNED, key: "other"})), 1)

    def test_rejects_a_profile_that_does_not_match(self) -> None:
        entitlements = PROFILE["Entitlements"]
        cases = (
            ({"Entitlements": {**entitlements, APP_ID: "TEAM123456.io.example.other"}}, "is for"),
            ({"Entitlements": {APP_ID: ID}}, "does not allow"),
            ({"TeamIdentifier": ["OTHER12345"]}, "belongs to"),
            ({"ProvisionsAllDevices": False}, "outside the App Store"),
            ({"DeveloperCertificates": [b"other"]}, "does not list the certificate"),
            ({"ExpirationDate": datetime(2026, 12, 26)}, "expired"),
        )
        for change, message in cases:
            with self.subTest(message=message):
                found = check(profile={**PROFILE, **change})
                self.assertEqual(len(found), 1, found)
                self.assertIn(message, found[0])


if __name__ == "__main__":
    unittest.main()
