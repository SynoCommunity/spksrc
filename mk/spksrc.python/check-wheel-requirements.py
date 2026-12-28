#!/usr/bin/env python3
"""Print wheel build requirements missing or older than a requested minimum.

Usage: check-wheel-requirements.py <requirement> [...]

Run with the build-side or cross-side Python to inspect that environment.
Requirements already installed are only reported when the installed version is
older than a requested lower bound, never to request a downgrade: explicit
crossenv pins remain authoritative. Falls back to a name-only check when
packaging is unavailable.
"""
import importlib.metadata
import re
import sys

try:
    from packaging.requirements import InvalidRequirement, Requirement
    from packaging.utils import canonicalize_name
    from packaging.version import InvalidVersion, Version
except ImportError:
    Requirement = None
    InvalidRequirement = ValueError
    Version = None
    InvalidVersion = ValueError

    def canonicalize_name(name):
        return re.sub(r"[-_.]+", "-", name).lower()


def installed_versions():
    versions = {}
    for dist in importlib.metadata.distributions():
        name = dist.metadata["Name"] or ""
        if not name:
            continue
        versions.setdefault(canonicalize_name(name), []).append(dist.version)
    return versions


def simple_name(requirement):
    match = re.match(r"\s*([A-Za-z0-9][A-Za-z0-9._-]*)", requirement)
    return canonicalize_name(match.group(1)) if match else None


def requires_newer(installed_version, specifier):
    """Return True when specifier asks for a newer version than installed."""
    try:
        installed = Version(installed_version)
    except InvalidVersion:
        return False
    for spec in specifier:
        if spec.operator not in ("==", "===", ">", ">=", "~="):
            continue
        if spec.operator == "===" or spec.version.endswith(".*"):
            continue
        try:
            wanted = Version(spec.version)
        except InvalidVersion:
            continue
        if spec.operator == ">=" and installed < wanted:
            return True
        if spec.operator == ">" and installed <= wanted:
            return True
        if spec.operator in ("==", "~=") and installed < wanted:
            return True
    return False


def requirement_is_missing(requirement, installed):
    if Requirement is None:
        name = simple_name(requirement)
        return bool(name and name not in installed)
    try:
        req = Requirement(requirement)
    except InvalidRequirement:
        name = simple_name(requirement)
        return bool(name and name not in installed)
    if req.marker and not req.marker.evaluate():
        return False
    versions = installed.get(canonicalize_name(req.name), [])
    satisfied = any(req.specifier.contains(v, prereleases=True) for v in versions)
    needs_upgrade = any(requires_newer(v, req.specifier) for v in versions)
    return bool(not versions or req.url or (not satisfied and needs_upgrade))


def main():
    installed = installed_versions()
    for requirement in sys.argv[1:]:
        if requirement_is_missing(requirement, installed):
            print(requirement)


if __name__ == "__main__":
    main()
