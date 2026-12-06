#!/usr/bin/env python3
#
# Make the statically linked musl in the upstream 32-bit binaries fall back
# to the legacy syscalls on old Synology kernels.
#
# On 32-bit targets musl >= 1.2 first tries clock_gettime64 and statx and
# only falls back to clock_gettime and fstatat64 when the kernel answers
# ENOSYS. Some Synology 3.x kernels use these syscall numbers for their own
# proprietary syscalls and answer EINVAL, so the fallback never runs and Rust
# std panics in Timespec::now().
#
# The syscall number loaded right before the syscall instruction is replaced
# by an unassigned one (0xffff), so every kernel answers ENOSYS and musl takes
# its own legacy path. The instruction length is unchanged.

import re
import sys
from pathlib import Path

NOSYS = 0xFFFF

SYSCALLS = {
    "i386": {"statx": 383, "clock_gettime64": 403},
    "armv7": {"statx": 397, "clock_gettime64": 403},
}


def i386_sites(data, nr):
    # mov $nr,%eax ; up to 12 bytes of argument setup ; call *%gs:0x10
    pattern = re.compile(
        re.escape(b"\xb8" + nr.to_bytes(4, "little")) + rb".{0,12}?\x65\xff\x15\x10\x00\x00\x00",
        re.DOTALL,
    )
    return [(m.start() + 1, NOSYS.to_bytes(4, "little")) for m in pattern.finditer(data)]


def thumb2_movw(rd, imm):
    hw1 = 0xF240 | (((imm >> 11) & 1) << 10) | (imm >> 12)
    hw2 = (((imm >> 8) & 7) << 12) | (rd << 8) | (imm & 0xFF)
    return hw1.to_bytes(2, "little") + hw2.to_bytes(2, "little")


def armv7_sites(data, nr):
    # Thumb-2: movw rX,#nr ; up to 3 register moves ; svc #0
    sites = []
    for rd in range(13):
        pattern = re.compile(
            re.escape(thumb2_movw(rd, nr)) + rb"(?:..){0,3}?\x00\xdf", re.DOTALL
        )
        sites += [(m.start(), thumb2_movw(rd, NOSYS)) for m in pattern.finditer(data) if m.start() % 2 == 0]
    return sites


FINDERS = {"i386": i386_sites, "armv7": armv7_sites}


def main():
    if len(sys.argv) < 3 or sys.argv[1] not in SYSCALLS:
        raise SystemExit(f"usage: {sys.argv[0]} <{'|'.join(SYSCALLS)}> <binary>...")

    arch = sys.argv[1]
    for path in map(Path, sys.argv[2:]):
        data = bytearray(path.read_bytes())
        for name, nr in SYSCALLS[arch].items():
            sites = FINDERS[arch](data, nr)
            if not sites:
                raise SystemExit(f"{path}: no {arch} {name} syscall site found")
            for offset, replacement in sites:
                data[offset : offset + len(replacement)] = replacement
                print(f"{path.name}: {name} redirected to ENOSYS at offset 0x{offset:x}")
        path.write_bytes(data)


if __name__ == "__main__":
    main()
