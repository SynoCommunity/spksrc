"""spksrc.common/report.py -- what the scripts printing for make share: the colours, the
variables make pipes, and the choice of a view. help.py is one of them.

make decides; the scripts only print. A recipe runs one as
  { $(call report_vars,<names>) } | $(call report,<script>,<view>)
which pipes one line per variable, VAR <name>=<value> (logs.mk).

Colours follow _COLOR, which the first make of a run decides (logs.mk).
"""

import os
import sys

COLOUR = os.environ.get("_COLOR") == "1"


def c(code):
    return "\033[%sm" % code if COLOUR else ""


BOLD, GREEN, YELLOW, CYAN, RST = c(1), c(32), c(33), c(36), c(0)


def out(text=""):
    sys.stdout.write(text + "\n")


class Input:
    """What make piped: its variables."""

    def __init__(self, lines):
        self.var = {}
        for line in lines:
            if line.startswith("VAR "):
                k, _, v = line[4:].partition("=")
                self.var[k] = v.strip()

    def __getitem__(self, k):
        return self.var.get(k, "")

    def words(self, k):
        return self[k].split()


def run(views):
    """Print the view named on the command line, from what make piped."""
    sys.stdout.reconfigure(encoding="utf-8")
    return views[sys.argv[1]](Input(sys.stdin.read().splitlines()))
