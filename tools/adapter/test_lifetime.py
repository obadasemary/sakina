import os
import signal
import subprocess
import sys
import time
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
SCRIPT = REPO / "mediaremote-adapter/mediaremote-adapter.pl"
FRAMEWORK = REPO / "mediaremote-adapter/MediaRemoteAdapter.framework"
STREAM = ["/usr/bin/perl", str(SCRIPT), str(FRAMEWORK), "stream", "--micros"]
LIFELINE = "--end-with-stdin"
SETTLE = 1
LIMIT = 2

MIDDLE = """
import subprocess, sys
helper = subprocess.Popen(sys.argv[1:], stdin=subprocess.PIPE, stdout=subprocess.DEVNULL)
print(helper.pid, flush=True)
sys.stdin.readline()
helper.stdin.close()
helper.wait()
"""


def processes():
    listing = subprocess.run(["/bin/ps", "-Ao", "pid=,ppid=,stat="], capture_output=True, text=True, check=True)
    rows = (line.split() for line in listing.stdout.splitlines())
    return {int(pid): (int(parent), state) for pid, parent, state in rows}


def with_children(pid):
    running = processes()
    found = [pid]
    for current in found:
        found += [child for child, (parent, _) in running.items() if parent == current]
    return found


def alive(pids):
    running = processes()
    return [pid for pid in pids if pid in running and not running[pid][1].startswith("Z")]


def left_after_limit(pids):
    deadline = time.monotonic() + LIMIT
    while alive(pids) and time.monotonic() < deadline:
        time.sleep(0.05)
    return alive(pids)


@unittest.skipUnless(sys.platform == "darwin", "the adapter runs on macOS only")
@unittest.skipUnless(FRAMEWORK.exists(), f"{FRAMEWORK} is missing")
class LifetimeTests(unittest.TestCase):
    def start(self, *options):
        middle = subprocess.Popen(
            [sys.executable, "-c", MIDDLE, *STREAM, *options],
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            text=True,
        )
        started = []
        self.addCleanup(self.stop, middle, started)
        started.append(int(middle.stdout.readline()))
        time.sleep(SETTLE)
        started[:] = with_children(started[0])
        self.assertEqual(alive(started), started, "the helper ended before the test began")
        return middle, started

    def stop(self, middle, started):
        for pid in alive(started):
            os.kill(pid, signal.SIGKILL)
        middle.kill()
        middle.wait()
        middle.stdin.close()
        middle.stdout.close()

    def test_ends_when_the_pipe_closes(self):
        middle, started = self.start(LIFELINE)
        middle.stdin.write("\n")
        middle.stdin.flush()
        self.assertEqual(left_after_limit(started), [])

    def test_ends_when_the_app_is_killed(self):
        middle, started = self.start(LIFELINE)
        middle.kill()
        self.assertEqual(left_after_limit(started), [])

    def test_leaves_no_watcher_when_the_helper_is_killed(self):
        _, started = self.start(LIFELINE)
        self.assertEqual(len(started), 2)
        os.kill(started[0], signal.SIGKILL)
        self.assertEqual(left_after_limit(started), [])

    def test_ignores_standard_input_unless_asked(self):
        helper = subprocess.Popen(STREAM, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL)
        self.addCleanup(helper.wait)
        self.addCleanup(helper.kill)
        time.sleep(SETTLE)
        self.assertIsNone(helper.poll())
        self.assertEqual(with_children(helper.pid), [helper.pid])


if __name__ == "__main__":
    unittest.main()
