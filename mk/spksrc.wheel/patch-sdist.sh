#!/bin/sh
# Extract an sdist and apply the selected patches with -p0.
# The patch list may be empty, in which case the sdist is only unpacked.
set -eu

sdist=$1
dest=$2
shift 2

[ -f "$sdist" ] || {
    echo "ERROR: missing sdist: $sdist" >&2
    exit 2
}

rm -rf "$dest"
mkdir -p "$dest"

python3 - "$sdist" "$dest" <<'PY'
import os
import shutil
import sys
import tarfile
import zipfile
from pathlib import Path

sdist = Path(sys.argv[1])
dest = Path(sys.argv[2]).resolve()


def fail(message):
    raise SystemExit(f"ERROR: {message} in {sdist}")


def safe_target(relpath):
    target = (dest / relpath).resolve()
    if target != dest and dest not in target.parents:
        fail(f"unsafe path {relpath}")
    return target


def strip_top(names):
    tops = set()
    has_dir = False
    for name in names:
        parts = [p for p in name.replace("\\", "/").split("/") if p not in ("", ".")]
        if parts:
            tops.add(parts[0])
            has_dir = has_dir or len(parts) > 1
    return has_dir and len(tops) == 1


def member_relpath(name, strip):
    normalized = name.replace("\\", "/")
    parts = normalized.split("/")
    if normalized.startswith("/") or ".." in parts:
        fail(f"unsafe path {name}")
    parts = [p for p in parts if p not in ("", ".")]
    if strip:
        parts = parts[1:]
    if not parts:
        return None
    return Path(*parts)


def write_file(target, source, mode=0o644):
    target.parent.mkdir(parents=True, exist_ok=True)
    with source, open(target, "wb") as output:
        shutil.copyfileobj(source, output)
    if mode:
        os.chmod(target, mode)


if tarfile.is_tarfile(sdist):
    with tarfile.open(sdist, "r:*") as archive:
        members = archive.getmembers()
        strip = strip_top(member.name for member in members)
        for member in members:
            relpath = member_relpath(member.name, strip)
            if relpath is None:
                continue
            target = safe_target(relpath)
            if member.isdir():
                target.mkdir(parents=True, exist_ok=True)
            elif member.isfile():
                write_file(target, archive.extractfile(member), member.mode & 0o777)
            elif member.issym():
                link_target = (target.parent / member.linkname).resolve()
                if link_target != dest and dest not in link_target.parents:
                    fail(f"unsafe symlink {member.name} -> {member.linkname}")
                target.parent.mkdir(parents=True, exist_ok=True)
                os.symlink(member.linkname, target)
            else:
                fail(f"unsupported tar entry {member.name}")
elif zipfile.is_zipfile(sdist):
    with zipfile.ZipFile(sdist) as archive:
        strip = strip_top(archive.namelist())
        for info in archive.infolist():
            if info.is_dir():
                continue
            relpath = member_relpath(info.filename, strip)
            if relpath is None:
                continue
            target = safe_target(relpath)
            mode = (info.external_attr >> 16) & 0o777
            write_file(target, archive.open(info), mode or 0o644)
else:
    fail("unsupported archive format")
PY

for patchfile in "$@"; do
    case $patchfile in
        /*) ;;
        *) patchfile=$(cd "$(dirname "$patchfile")" && pwd)/$(basename "$patchfile") ;;
    esac
    patch -d "$dest" -p0 -i "$patchfile"
done
