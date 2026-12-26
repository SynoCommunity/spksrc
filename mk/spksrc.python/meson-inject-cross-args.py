#!/usr/bin/env python3
"""Inject --cross-file arguments into the [tool.meson-python.args] setup table.

meson-python reads setup args from this table for every meson invocation,
including the metadata-generation setup that does not receive config-settings,
so cross files placed here are applied consistently across the build.

Handles three cases: an existing setup key, an existing args section without
a setup key, and a pyproject with no args section at all. Existing arguments
are preserved and new arguments are only added once.
"""
import re
import sys

path, args = sys.argv[1], sys.argv[2:]
args = list(dict.fromkeys(args))
if not args:
    sys.exit(0)


def quote_args(values):
    return ", ".join('"%s"' % value for value in values)


lines = open(path).read().split("\n")

header = None
for i, line in enumerate(lines):
    if line.strip() == "[tool.meson-python.args]":
        header = i
        break

if header is None:
    with open(path, "a") as handle:
        handle.write(
            "\n[tool.meson-python.args]\nsetup = [%s]\n" % quote_args(args)
        )
    sys.exit(0)

end = len(lines)
for j in range(header + 1, len(lines)):
    if lines[j].startswith("["):
        end = j
        break

for j in range(header + 1, end):
    match = re.match(r"(\s*setup\s*=\s*\[)([^\]]*)(\])", lines[j])
    if match:
        existing = set(re.findall(r'["\']([^"\']*)["\']', match.group(2)))
        new_args = [arg for arg in args if arg not in existing]
        if not new_args:
            sys.exit(0)
        sep = ", " if match.group(2).strip() else ""
        lines[j] = (
            match.group(1)
            + match.group(2)
            + sep
            + quote_args(new_args)
            + match.group(3)
        )
        break
else:
    lines.insert(header + 1, "setup = [%s]" % quote_args(args))

open(path, "w").write("\n".join(lines))
