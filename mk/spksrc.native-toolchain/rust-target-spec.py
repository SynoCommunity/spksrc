#!/usr/bin/env python3
"""Rewrite rustc's JSON target spec for the SynoCommunity toolchain."""
import json
import os
import re
import sys

spec = json.load(sys.stdin)
spec["vendor"] = "synology"
spec.pop("is-builtin", None)

flags = os.environ.get("TC_EXTRA_RUSTFLAGS", "").strip()
cpu = re.search(r"-Ctarget-cpu=(\S+)", flags)
if cpu:
    spec["cpu"] = cpu.group(1)
features = re.search(r"-Ctarget-feature=(\S+)", flags)
if features:
    spec["features"] = features.group(1)

description = "SynoCommunity custom rustc toolchain (from %s)" % os.environ[
    "RUST_TARGET_JSON_BASE"
]
if flags:
    description += "; cpu/features baked into the spec: %s" % flags
max_atomic_width = os.environ.get("RUST_MAX_ATOMIC_WIDTH", "").strip()
if max_atomic_width:
    spec["max-atomic-width"] = int(max_atomic_width)

spec["metadata"] = {
    "description": description,
    "tier": 3,
    "std": True,
    "host_tools": False,
}
json.dump(spec, sys.stdout, indent=2)
