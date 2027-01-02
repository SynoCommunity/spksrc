#!/usr/bin/env python3
"""spksrc.common/help.py -- prints make help. Views:

  root      the root Makefile's targets
  package   a package's targets, by the tree it lives in; with an arch, help.mk runs its
            overlay and check after it
"""

import re
import sys

from report import BOLD, CYAN, GREEN, RST, YELLOW, out, run


def root(v):
    """The root targets carrying a "## description", under their "##@ section"; HELP_TOPIC
    keeps those whose section or name contains it."""
    topic, section, shown, matched = v["HELP_TOPIC"], "", "", 0

    def item(width, target, text):
        out("  %s%-*s%s %s" % (CYAN, width, target, RST, text))

    out("\n%sspksrc%s - Synology package build system" % (BOLD, RST))
    for makefile in v.words("HELP_MAKEFILES"):
        with open(makefile, encoding="utf-8", errors="replace") as f:
            for line in f.read().split("\n"):
                if line.startswith("##@"):
                    section = line[4:]
                elif re.match(r"[a-zA-Z0-9_%-]+:.*##[^@]", line):
                    name, text = line.split(":")[0], re.sub(r".*##[ \t]*", "", line, count=1)
                    if topic.lower() not in (section + " " + name).lower():
                        continue
                    if section != shown:
                        out("\n%s%s%s" % (BOLD, section, RST))
                        shown = section
                    item(20, name, text)
                    matched += 1
    if not matched:
        out('\nNo target matches "%s".' % topic)
    elif not topic:
        out("\n%sPer-package (pattern) targets%s" % (BOLD, RST))
        item(28, "<spk>", "build one SPK (e.g. make tvheadend)")
        item(28, "spk-<spk>-<arch>-<tcversion>", "build one SPK for one arch (make spk-tvheadend-x64-7.1)")
        item(28, "native-<name>", "build one native tool (e.g. make native-cmake)")
        item(28, "toolchain-<arch>", "build one toolchain (make toolchain-x64-7.1)")
        item(28, "kernel-<arch>", "build one kernel module set")
    out("\nUse %smake help-<topic>%s to filter (e.g. %smake help-clean%s)\n" % (CYAN, RST, CYAN, RST))
    return 0


def package(v):
    """This package's targets: the sections its tree (cross, spk, toolchain, ...) has."""
    tree = v["HELP_TREE"]

    def section(title, note=""):
        out("\n%s%s%s%s" % (BOLD, title, RST, "  " + note if note else ""))

    def item(target, text):
        out("  %s%-24s%s %s" % (CYAN, target, RST, text))

    def hint(text):
        out("  %s%s%s" % (YELLOW, text, RST))

    build_arch = tree in ("cross", "spk", "kernel", "diyspk")
    packages = tree in ("cross", "spk", "diyspk")
    out("\n%s%s%s  (%s package)" % (BOLD, v["HELP_NAME"], RST, tree))
    if tree == "python":
        out("\n  %s%s%s" % (YELLOW, "built only as an spk dependency - it has no direct build here", RST))
    else:
        section("Build")
        if build_arch:
            item("arch-<arch>-<tcvers>", "build for one arch/version (e.g. arch-x64-7.1)")
        if tree in ("cross", "spk", "native", "diyspk"):
            item("<step>", "run one build step, in order:")
            out("  %-24s   %s" % ("", "download checksum extract patch configure compile install"
                                   + (" plist" if packages else "")))
        if build_arch:
            hint("  every <step> except download needs ARCH=<arch> TCVERSION=<tcvers>")
        if tree == "toolchain":
            item("tc_vars", "show the toolchain variables (TC_GCC, ...)")
        if tree == "toolkit":
            item("tk_vars", "show the toolkit variables")
        item("rustup <args>", "run rustup for the rust toolchain (e.g. make rustup show)")
        if packages:
            item("check-<arch>-<tcvers>", "list the capability gates an arch fails (also: ARCH=.. TCVERSION=.. check)")
            item("overlay-<arch>-<tcvers>", "what each overlay resolves to for an arch, and its work dir (also: ARCH=.. TCVERSION=.. overlay)")
            item("help-<arch>-<tcvers>", "this help, then that arch's overlays and check (also: ARCH=.. TCVERSION=.. help)")
            section("Multi-arch", "(needs 'make setup' once at the spksrc root first)")
            item("all-supported", "build for every supported arch")
            item("all-latest", "build for the latest toolchains only")
            if tree != "cross":
                item("publish-all-supported", "build and publish every supported arch (after 'make setup-synocommunity' + PUBLISH_API_KEY)")
                item("publish-all-latest", "build and publish the latest toolchains only")
        if tree in ("spk", "diyspk") and v["HELP_PYTHON"]:
            section("Python wheels", "(WHEELS=\"pkg1==ver pkg2==ver ...\" restricts the (re)build to those wheels; "
                                     "unset rebuilds all of the package's wheels, or its default crossenv)")
            item("wheel-<arch>-<tcvers>", "build the package's wheels for one arch")
            item("crossenv-<arch>-<tcvers>", "build the cross-compilation Python venv")
            item("download-wheels", "download the wheel sources only")
            item("wheelclean", "remove wheel build state (run before rebuilding)")
            item("wheelcleancache", "remove the local pip cache only (work-*/pip)")
            item("wheelcleanall", "wheelclean + caches, incl. the shared distrib/pip")
            item("crossenvclean", "remove the crossenv and wheel state")
            item("crossenvcleanall", "remove the crossenv, wheels and all caches")
    target = "%s-%s" % (v["ARCH"], v["TCVERSION"])
    if packages:
        section("Overlays", "(legacy archs only: a custom rustc / a modern binutils shipped beside the toolchain)")
        for switch, text, key in (("OVERLAY=ON|OFF", "the master switch: all of them at once", "HELP_OVERLAY"),
                                  ("OVERLAY_RUSTC=ON|OFF", "custom from-source rustc + synology triple", "HELP_OVERLAY_RUSTC"),
                                  ("OVERLAY_BINUTILS=ON|OFF", "overlay as/ld for every compile, not just the rust link", "HELP_OVERLAY_BINUTILS")):
            out("  %s%-24s%s %-62s %s%s%s" % (CYAN, switch, RST, text, GREEN, "current: " + (v[key] or "not set"), RST))
        hint("  command line > environment > local.mk > built-in defaults -- 'make setup' puts OVERLAY")
        hint("  in local.mk with ?=, and OVERLAY=OFF make ... still overrides it for one build")
        if v["ARCH"]:
            hint("  what they resolve to for %s: below (also: make overlay-%s)" % (target, target))
        else:
            hint("  help-<arch>-<tcvers> (or ARCH=... TCVERSION=...) adds that arch's overlays and check")
        hint("  details: docs/framework/toolchain.md (Overlay switches)")
    section("Inspect")
    item("dependency-tree", "print the resolved dependency graph")
    item("dependency-flat", "flat, de-duplicated dependency list")
    item("dependency-list", "raw per-package dependency list")
    hint("  DEPENDS_TYPE=\"DEPENDS BUILD_DEPENDS OPTIONAL_DEPENDS NATIVE_DEPENDS\" filters flat/list output")
    hint("  EXCLUDE_DEPENDS=\"cross/foo ...\" skips those dependencies and their subtrees")
    hint("  ARCH=... TCVERSION=... resolves the graph in that toolchain context")
    if tree != "python":
        section("Cleanup")
        item("clean", "remove all work directories")
        item("smart-clean", "remove this package's source and cookies (needs ARCH+TCVERSION)")
        section("Maintenance")
        item("download", "fetch the source archive(s)")
        item("digests", "regenerate the digests file (auto-runs download)")
        hint("  to refresh digests: make clean, delete the file in distrib/, then make digests")
    out("\nRun %smake help%s at the spksrc root for repo-wide targets (setup, ...)" % (CYAN, RST))
    # The heading of what help.mk runs next.
    if packages and v["ARCH"]:
        section(target)
    else:
        out()
    return 0


if __name__ == "__main__":
    sys.exit(run({"root": root, "package": package}))
