#!/usr/bin/env python3
"""Print shell-style quoted arguments one per line."""
import shlex
import sys

for arg in shlex.split(sys.argv[1] if len(sys.argv) > 1 else ""):
    print(arg)
