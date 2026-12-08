#!/bin/sh
# Extract an sdist and apply the selected patches with -p0.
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
tar xzf "$sdist" -C "$dest" --strip-components=1

for patchfile in "$@"; do
    case $patchfile in
        /*) ;;
        *) patchfile=$(cd "$(dirname "$patchfile")" && pwd)/$(basename "$patchfile") ;;
    esac
    patch -d "$dest" -p0 -i "$patchfile"
done
