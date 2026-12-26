#!/usr/bin/env python3
"""Exit successfully when a Python module is importable."""
import importlib.util
import sys

if len(sys.argv) != 2:
    raise SystemExit(2)
try:
    available = importlib.util.find_spec(sys.argv[1]) is not None
except (ImportError, ValueError):
    available = False
raise SystemExit(0 if available else 1)
