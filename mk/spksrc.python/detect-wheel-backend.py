#!/usr/bin/env python3
"""Detect a Python wheel source package build backend.

Usage: detect-wheel-backend.py <sdist-or-source-dir>

Prints "<kind> <backend>" on the first line, followed by one
"requires <requirement>" line for each PEP 517 build-system requirement.
The source archive is not fully extracted; only metadata and file names are read.
"""
import os
import re
import sys
import tarfile
import zipfile

try:
    import tomllib
except ImportError:  # pragma: no cover - fallback for older host Python
    tomllib = None


def read_text_file(path):
    try:
        with open(path, "r", encoding="utf-8", errors="replace") as handle:
            return handle.read()
    except OSError:
        return ""


NATIVE_MARKER_SUFFIXES = (".pyx", ".pyi.in", ".c", ".cc", ".cpp", ".cxx", ".rs")


def archive_members(path):
    if tarfile.is_tarfile(path):
        with tarfile.open(path, "r:*") as archive:
            for member in archive:
                if not member.isfile():
                    continue
                yield member.name, lambda m=member: archive.extractfile(m).read().decode(
                    "utf-8", "replace"
                )
        return
    if zipfile.is_zipfile(path):
        with zipfile.ZipFile(path) as archive:
            for name in archive.namelist():
                if name.endswith("/"):
                    continue
                yield name, lambda n=name: archive.read(n).decode("utf-8", "replace")


def source_metadata(source):
    pyproject = ""
    setup_py = ""
    native_markers = False
    if os.path.isdir(source):
        pyproject = read_text_file(os.path.join(source, "pyproject.toml"))
        setup_py = read_text_file(os.path.join(source, "setup.py"))
        for _, _, files in os.walk(source):
            if any(name.endswith(NATIVE_MARKER_SUFFIXES) for name in files):
                native_markers = True
                break
    else:
        for name, reader in archive_members(source):
            if not native_markers and name.endswith(NATIVE_MARKER_SUFFIXES):
                native_markers = True
            base = os.path.basename(name)
            if base == "pyproject.toml" and not pyproject:
                pyproject = reader()
            elif base == "setup.py" and not setup_py:
                setup_py = reader()
    return pyproject, setup_py, native_markers


def parsed_pyproject(pyproject):
    if not pyproject:
        return {}
    if tomllib is None:
        return {}
    try:
        return tomllib.loads(pyproject)
    except Exception:
        return {}


def build_backend(pyproject, data):
    backend = data.get("build-system", {}).get("build-backend")
    if backend:
        return backend
    match = re.search(
        r"(?ms)^\s*build-backend\s*=\s*['\"]([^'\"]+)['\"]", pyproject
    )
    return match.group(1) if match else "setuptools.build_meta"


def build_requires(pyproject, data):
    requires = data.get("build-system", {}).get("requires")
    if isinstance(requires, list):
        return [str(requirement) for requirement in requires]
    match = re.search(r"(?ms)^\s*requires\s*=\s*\[(.*?)\]", pyproject)
    if match:
        return re.findall(r"['\"]([^'\"]+)['\"]", match.group(1))
    return []


def classify(backend, setup_py, native_markers):
    lowered = backend.lower()
    if "mesonpy" in lowered or "meson-python" in lowered:
        return "meson"
    if "scikit_build" in lowered or "scikit-build" in lowered:
        return "cmake"
    if "maturin" in lowered:
        return "rust"
    if any(name in lowered for name in ("flit", "hatchling", "poetry", "pdm")):
        return "pure"

    setup_native = bool(
        re.search(r"\b(Extension|cythonize)\b", setup_py)
    )
    if native_markers or setup_native:
        return "setuptools-native"
    return "setuptools"


def main():
    if len(sys.argv) != 2:
        print("usage: detect-wheel-backend.py <sdist-or-source-dir>", file=sys.stderr)
        return 2
    source = sys.argv[1]
    if not os.path.exists(source):
        return 3
    pyproject, setup_py, native_markers = source_metadata(source)
    data = parsed_pyproject(pyproject)
    backend = build_backend(pyproject, data)
    print(classify(backend, setup_py, native_markers), backend)
    for requirement in build_requires(pyproject, data):
        print("requires", requirement)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
