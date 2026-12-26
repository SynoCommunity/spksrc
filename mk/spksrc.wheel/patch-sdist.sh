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

script_dir=$(cd "$(dirname "$0")" && pwd)
python3 "$script_dir/extract-sdist.py" "$sdist" "$dest"

for patchfile in "$@"; do
    case $patchfile in
        /*) ;;
        *) patchfile=$(cd "$(dirname "$patchfile")" && pwd)/$(basename "$patchfile") ;;
    esac
    patch -d "$dest" -p0 -i "$patchfile"
done
