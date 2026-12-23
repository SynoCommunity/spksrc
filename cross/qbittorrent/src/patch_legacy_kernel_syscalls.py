#!/usr/bin/env python3

import sys
from pathlib import Path

PATCHES = {
    "armv7": (
        (
            "clock_gettime64",
            bytes.fromhex("40f29313bc461f4600df674610f1260f26d1"),
            0,
            bytes.fromhex("00f007b8"),
        ),
        (
            "statx",
            bytes.fromhex("46f40062b8463f4600df47460146002840f08f80"),
            16,
            bytes.fromhex("00f092b8"),
        ),
        (
            "utimensat_time64",
            bytes.fromhex("10f1260f08d118f1004249f10002"),
            4,
            bytes.fromhex("00bf"),
        ),
        (
            "futex_time64",
            bytes.fromhex("10f1260fd6d0071de4d0f0b1"),
            4,
            bytes.fromhex("d6e7"),
        ),
    ),
    "x86": (
        (
            "clock_gettime64",
            bytes.fromhex("b89301000089d987da65ff151000000087da83f8da756a"),
            0,
            bytes.fromhex("e912000000"),
        ),
        (
            "statx",
            bytes.fromhex("65ff151000000083f8da7416"),
            10,
            bytes.fromhex("eb16"),
        ),
        (
            "fstatat_statx",
            bytes.fromhex("85c00f85bd0200000fb7bc24bc000000"),
            2,
            bytes.fromhex("e9c302000090"),
        ),
        (
            "utimensat_time64",
            bytes.fromhex("83f8da0f85500200008b442410"),
            3,
            bytes.fromhex("909090909090"),
        ),
        (
            "futex_time64",
            bytes.fromhex("89c183f8da0f845affffffeb8d"),
            5,
            bytes.fromhex("e95bffffff90"),
        ),
    ),
}


def main():
    if len(sys.argv) != 3:
        raise SystemExit(f"usage: {sys.argv[0]} <binary> <armv7|x86>")

    path = Path(sys.argv[1])
    arch = sys.argv[2]

    try:
        patches = PATCHES[arch]
    except KeyError:
        raise SystemExit(f"unsupported architecture: {arch}")

    data = bytearray(path.read_bytes())
    for name, pattern, patch_offset, replacement in patches:
        count = data.count(pattern)
        if count != 1:
            raise SystemExit(
                f"expected exactly one {arch} {name} pattern in {path}, found {count}"
            )

        offset = data.index(pattern) + patch_offset
        data[offset : offset + len(replacement)] = replacement
        print(f"Patched {arch} {name} fallback at offset 0x{offset:x}")

    path.write_bytes(data)


if __name__ == "__main__":
    main()
