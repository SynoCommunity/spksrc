#!/usr/bin/env python3
"""Inject --cross-file arguments into the [tool.meson-python.args] setup table.

meson-python reads setup args from this table for every meson invocation,
including the metadata-generation setup that does not receive config-settings,
so cross files placed here are applied consistently across the build.

Handles three cases: an existing setup key, an existing args section without
a setup key, and a pyproject with no args section at all. Existing arguments
are preserved and new arguments are only added once. Multiline setup arrays
are normalized to a single-line array when new arguments are added.
"""
import json
import re
import sys

path, args = sys.argv[1], sys.argv[2:]
args = list(dict.fromkeys(args))
if not args:
    sys.exit(0)


def quote_args(values):
    return ", ".join(json.dumps(value) for value in values)


def find_array_end(text, start):
    depth = 0
    quote = None
    escaped = False
    comment = False
    for index in range(start, len(text)):
        char = text[index]
        if comment:
            if char == "\n":
                comment = False
        elif quote == '"':
            if escaped:
                escaped = False
            elif char == "\\":
                escaped = True
            elif char == '"':
                quote = None
        elif quote == "'":
            if char == "'":
                quote = None
        elif char == "#":
            comment = True
        elif char in ('"', "'"):
            quote = char
        elif char == "[":
            depth += 1
        elif char == "]":
            depth -= 1
            if depth == 0:
                return index
    return -1


def parse_array_strings(array_text):
    values = []
    index = 0
    while index < len(array_text):
        char = array_text[index]
        if char == "#":
            newline = array_text.find("\n", index)
            index = len(array_text) if newline == -1 else newline + 1
        elif char == '"':
            end = index + 1
            escaped = False
            while end < len(array_text):
                current = array_text[end]
                if escaped:
                    escaped = False
                elif current == "\\":
                    escaped = True
                elif current == '"':
                    break
                end += 1
            if end >= len(array_text):
                break
            raw = array_text[index:end + 1]
            try:
                values.append(json.loads(raw))
            except ValueError:
                values.append(raw[1:-1])
            index = end + 1
        elif char == "'":
            end = array_text.find("'", index + 1)
            if end == -1:
                break
            values.append(array_text[index + 1:end])
            index = end + 1
        else:
            index += 1
    return values


text = open(path).read()
lines = text.splitlines(keepends=True)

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
    if lines[j].lstrip().startswith("["):
        end = j
        break

section = "".join(lines[header + 1:end])
match = re.search(r"(?m)^([ \t]*)setup[ \t]*=[ \t]*\[", section)
if not match:
    lines.insert(header + 1, "setup = [%s]\n" % quote_args(args))
    open(path, "w").write("".join(lines))
    sys.exit(0)

open_bracket = section.find("[", match.start())
close_bracket = find_array_end(section, open_bracket)
if close_bracket == -1:
    print(f"ERROR: unclosed setup array in {path}", file=sys.stderr)
    sys.exit(1)

existing = parse_array_strings(section[open_bracket + 1:close_bracket])
existing_set = set(existing)
new_args = [arg for arg in args if arg not in existing_set]
if not new_args:
    sys.exit(0)

prefix = section[match.start():open_bracket + 1]
replacement = prefix + quote_args(existing + new_args) + "]"
section = section[:match.start()] + replacement + section[close_bracket + 1:]
lines[header + 1:end] = [section]
open(path, "w").write("".join(lines))
