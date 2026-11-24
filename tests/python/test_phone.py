"""phone.py: the watcher ends with its reader (nothing here reaches D-Bus)."""
import os
import sys
import unittest

from rice_sandbox import LIVE_SCRIPTS

sys.path.insert(0, str(LIVE_SCRIPTS))
import phone  # noqa: E402  (the live scripts folder goes on the path first)
from gi.repository import GLib  # noqa: E402


class WatcherTest(unittest.TestCase):
    def run_on_pipe(self, reader_closed_after_ms):
        """Runs a loop watched by quit_when_unread on a pipe, for 1 s at most; True when the watch ended it."""
        read_end, write_end = os.pipe()
        self.addCleanup(os.close, write_end)
        loop = GLib.MainLoop()
        phone.quit_when_unread(loop, write_end)
        timed_out = []
        GLib.timeout_add(1000, lambda: timed_out.append(True) or loop.quit())
        if reader_closed_after_ms is None:
            self.addCleanup(os.close, read_end)
        else:
            GLib.timeout_add(reader_closed_after_ms, lambda: os.close(read_end) or GLib.SOURCE_REMOVE)
        loop.run()
        return not timed_out

    def test_the_loop_ends_when_the_reader_is_gone(self):
        self.assertTrue(self.run_on_pipe(reader_closed_after_ms=50))

    def test_the_loop_runs_while_someone_reads(self):
        self.assertFalse(self.run_on_pipe(reader_closed_after_ms=None))


if __name__ == "__main__":
    unittest.main()
