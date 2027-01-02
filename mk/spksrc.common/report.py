"""spksrc.common/report.py -- what the scripts printing for make share: the colours, the
variables make pipes, and the choice of a view. They are help.py, overlay.py and check.py.

make decides; the scripts only print. A recipe runs one as
  { $(call report_vars,<names>) } | $(call report,<script>,<view>)
which pipes one line per variable, VAR <name>=<value> (logs.mk).

Colours follow _COLOR, which the first make of a run decides (logs.mk).
"""

import os
import re
import sys

COLOUR = os.environ.get("_COLOR") == "1"


def c(code):
    return "\033[%sm" % code if COLOUR else ""


BOLD, DIM, RED, GREEN, YELLOW, CYAN, RST = c(1), c(2), c(31), c(32), c(33), c(36), c(0)


def out(text=""):
    sys.stdout.write(text + "\n")


OK, BAD, GREY = GREEN + "✓" + RST, RED + "✗" + RST, DIM + "✗" + RST


def verdict(ok, wide=False):
    """wide: as wide as a refusal, for a line beside one."""
    return OK + " " + GREEN + "OK" + RST + ("     " if wide else "") if ok else BAD + " " + RED + "REFUSED" + RST


def marked(label, ok, text, wide=False):
    """A label, its mark and what it says, in the same columns in every report."""
    return "%-17s   %s   %s" % (label, verdict(ok, wide), text)


def start_line(label, ok, text="", details="", wide=False):
    """One of the lines an arch build starts with: its mark, what it says, and the target
    that details it, in one column whichever script prints the line."""
    line = "===>  " + marked(label, ok, text, wide)
    pad = max(2, 94 - len(re.sub(r"\x1b\[[0-9;]*m", "", line)))
    out(line + (" " * pad + DIM + "[make " + details + "]" + RST if details else ""))


class Input:
    """What make piped: its variables, and the other lines as they came (check's walks)."""

    def __init__(self, lines):
        self.var, self.walk = {}, []
        for line in lines:
            if line.startswith("VAR "):
                k, _, v = line[4:].partition("=")
                self.var[k] = v.strip()
            else:
                self.walk.append(line)

    def __getitem__(self, k):
        return self.var.get(k, "")

    def words(self, k):
        return self[k].split()


def run(views):
    """Print the view named on the command line, from what make piped."""
    sys.stdout.reconfigure(encoding="utf-8")
    return views[sys.argv[1]](Input(sys.stdin.read().splitlines()))
