#!/usr/bin/env python3
from __future__ import annotations

import os
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from measure import LIMITS, Result, Sample, failures, find_app, helpers, read, summarize  # noqa: E402

BUNDLE = "/Users/me/My Apps/Sakina.app"
RUNNING = {
    1: f"{BUNDLE}/Contents/MacOS/Sakina",
    2: f"/usr/bin/perl {BUNDLE}/Contents/Resources/mediaremote-adapter.pl {BUNDLE}/x stream",
    3: f"{BUNDLE}/Contents/XPCServices/BoringNotchXPCHelper.xpc/Contents/MacOS/BoringNotchXPCHelper",
    4: f"grep {BUNDLE}/Contents/MacOS/Sakina",
    5: "/Applications/Other.app/Contents/MacOS/Other",
}


def sample(cpu: float, memory: float = 80, start: int = 1, wakeups: int = 0) -> Sample:
    return Sample(start=start, cpu_seconds=cpu, wakeups=wakeups, memory=memory)


class MeasureTests(unittest.TestCase):
    def test_finds_the_app_and_only_its_helpers(self) -> None:
        self.assertEqual(find_app(RUNNING, None), (1, BUNDLE))
        self.assertEqual(set(helpers(RUNNING, 1, BUNDLE)), {2, 3})

    def test_asks_which_app_when_two_are_running(self) -> None:
        running = {**RUNNING, 9: "/Applications/Sakina.app/Contents/MacOS/Sakina"}
        with self.assertRaisesRegex(ValueError, "--pid"):
            find_app(running, None)
        self.assertEqual(find_app(running, 9), (9, "/Applications/Sakina.app"))

    def test_refuses_a_process_that_is_not_sakina(self) -> None:
        with self.assertRaisesRegex(ValueError, "not Sakina"):
            find_app(RUNNING, 5)
        with self.assertRaisesRegex(ValueError, "not running"):
            find_app({5: RUNNING[5]}, None)

    def test_adds_up_the_app_and_its_helpers(self) -> None:
        result = summarize(
            [{1: sample(10, 80, wakeups=5), 2: sample(3, 7)}, {1: sample(11, 90, wakeups=25), 2: sample(4, 8)}],
            seconds=10,
        )
        self.assertAlmostEqual(result.cpu, 20)
        self.assertAlmostEqual(result.memory, 98)
        self.assertAlmostEqual(result.wakeups, 2)

    def test_a_restarted_helper_counts_from_zero(self) -> None:
        result = summarize([{2: sample(50, start=1)}, {2: sample(2, start=9)}], seconds=10)
        self.assertAlmostEqual(result.cpu, 20)

    def test_reports_every_limit_that_is_passed(self) -> None:
        good = Result(seconds=60, cpu=0.5, memory=120, wakeups=1)
        bad = Result(seconds=60, cpu=0.6, memory=121, wakeups=1)
        self.assertEqual(failures(good, LIMITS["idle"], start_memory=100), [])
        self.assertEqual(len(failures(bad, LIMITS["idle"], start_memory=100)), 3)

    def test_reads_a_real_process(self) -> None:
        first = read(os.getpid())
        self.assertGreater(first.memory, 1)
        self.assertLess(first.memory, 1000)
        self.assertAlmostEqual(first.cpu_seconds, sum(os.times()[:2]), delta=0.2)
        self.assertIsNone(read(2**30))


if __name__ == "__main__":
    unittest.main()
