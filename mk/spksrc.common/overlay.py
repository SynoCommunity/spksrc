#!/usr/bin/env python3
"""spksrc.common/overlay.py -- prints what spksrc.common/overlay.mk decided. Views:

  overlay   make overlay: each component's state, its switches and what the arch ships
  brief     the two lines an arch build starts with: the toolchain, then its overlays

rules/overlay.mk says which variables it pipes; check.py prints the same toolchain rows.
"""

import glob
import os
import subprocess
import sys

from report import BOLD, DIM, GREEN, RED, RST, YELLOW, marked, out, run, start_line, verdict


def rustup(v):
    """The rustc rustup gives where no overlay does; for stable, the release, once installed.
    TC_RUSTC is the work dir's: not read when that was made with the rust overlay."""
    if v["TC_RUSTC"] != "stable" and "RUSTC" not in v.words("_TC_VARS_OVERLAY_CHANGED"):
        return v["TC_RUSTC"], "rustup"
    for path in glob.glob(v["RUSTUP_HOME"] + "/toolchains/stable-*/bin/rustc"):
        try:
            return subprocess.check_output([path, "--version"], text=True).split()[1], "rustup stable"
        except (OSError, subprocess.CalledProcessError, IndexError):
            pass
    return "stable", "rustup"


def toolchain(v):
    """Two rows: what Synology ships, green where a build takes it and grey where not (glibc
    and kernel never change), then what the overlays put in its place, in bold green, and
    rustc, which Synology does not ship: an overlay's, or rustup's."""
    o = Overlays(v)
    syno, ovl = [], []
    for comp, name, vendor in (("BINUTILS", "binutils", v["_ovl_vendor_binutils"] or v["TC_BINUTILS"]),
                               ("GCC", "gcc", v["TC_GCC_VENDOR"] or v["TC_GCC"])):
        state, colour = o.state(comp)
        given = o.version(comp) if state == "ON" else state
        if o.refused(comp):
            given = o.version(comp) + " (not available)"
        width = max(len(vendor), len(given))
        syno.append("%s%s %-*s%s" % (DIM if state == "ON" else GREEN, name, width, vendor, RST))
        ovl.append("%s%s%s %s%-*s%s" % (colour if state == "ON" else DIM, name, RST, colour, width, given, RST))
    syno += [DIM + "glibc " + v["TC_GLIBC"] + RST, DIM + "kernel " + v["TC_KERNEL"] + RST]

    state, colour = o.state("RUSTC")
    if o.refused("RUSTC"):
        ovl.append("%srustc%s %s%s (not available)%s" % (DIM, RST, RED, o.version("RUSTC"), RST))
    elif state != "ON":
        version, source = rustup(v)
        if state == "OFF":
            ovl.append("%srustc%s %sOFF%s %s(%s %s)%s" % (DIM, RST, colour, RST, GREEN, source, version, RST))
        else:
            ovl.append("%srustc %s (%s)%s" % (GREEN, version, source, RST))
    elif v["OVERLAY_RUSTC_GCC_FALLBACK"]:
        ovl.append("%srustc %s (built with vendor gcc %s)%s" % (YELLOW, o.version("RUSTC"), o.rust_gcc(), RST))
    else:
        ovl.append(colour + "rustc " + o.version("RUSTC") + RST)
    return ("Synology (vendor)", " · ".join(syno)), ("Overlays (spksrc)", " · ".join(ovl))


class Overlays:
    """What spksrc.common/overlay.mk decided, per component (BINUTILS, GCC, RUSTC)."""

    def __init__(self, v):
        self.v = v
        self.tc = v["_OVERLAY_TC"]

    def on(self, comp):
        return bool(self.v["_OVERLAY_%s_ON" % comp])

    def na(self, comp):
        """The gcc overlay asked for and shipped, but off for package builds: N/A."""
        return comp == "GCC" and self.v["_ovl_asked_GCC"] and not self.on(comp) and self.shipped("GCC")

    def shipped(self, comp):
        return [os.path.basename(d) for d in self.v.words("_OVERLAY_%s_ANY" % comp)]

    def refused(self, comp):
        """A version asked for that the arch does not ship: the build stops."""
        return comp in self.v.words("_OVERLAY_VERSIONS_MISSING")

    def state(self, comp):
        """The state and its colour, in the table and at the start of a build."""
        if self.refused(comp):
            return "OFF", RED
        if not self.shipped(comp):
            return "NONE", DIM
        if self.na(comp):
            return "N/A", DIM
        return ("ON", BOLD + GREEN) if self.on(comp) else ("OFF", YELLOW)

    def version(self, comp):
        return self.v["OVERLAY_%s_VERSION" % comp]

    def defaulted(self, comp):
        return bool(self.v["_OVERLAY_%s_VERSION_DEFAULTED" % comp])

    def missing(self, comp):
        return bool(self.v["OVERLAY_%s_VERSION_MISSING" % comp])

    def newest(self, comp, versions):
        """The versions, the default's marked (newest) where [default] took it."""
        mark = (self.on(comp) or self.na(comp)) and self.defaulted(comp)
        return " ".join(x + (" (newest)" if mark and x == self.version(comp) else "") for x in versions)

    def versions(self, comp, name):
        prefix = "%s_%s-" % (self.tc, name)
        return [d[len(prefix):] if d.startswith(prefix) else d for d in self.shipped(comp)]

    def vswitch(self, comp):
        return "OVERLAY_%s_VERSION=%s" % (comp, "[default]" if self.defaulted(comp) else self.version(comp))

    # The rust overlays, grouped by the gcc they were built with.
    def rust_gccs(self):
        return sorted({d.split("_gcc-")[-1] for d in self.shipped("RUSTC")})

    def rust_vers(self, gcc):
        prefix = self.tc + "_rust-"
        return sorted({(d[len(prefix):] if d.startswith(prefix) else d).split("_gcc-")[0]
                       for d in self.shipped("RUSTC") if d.endswith("_gcc-" + gcc)})

    def rust_gcc(self):
        """The gcc the selected rust overlay was built with."""
        dirs = self.v.words("_OVERLAY_RUSTC_DIR")
        return os.path.basename(dirs[0]).split("_gcc-")[-1] if dirs else ""

    def rust_pool(self, gcc):
        vers = self.rust_vers(gcc)
        return self.newest("RUSTC", vers) if gcc == self.rust_gcc() else " ".join(vers)

    def any(self):
        return any(self.shipped(c) for c in ("BINUTILS", "GCC", "RUSTC"))

    def requested_missing(self):
        v = self.v
        return any(v[k] for k in ("OVERLAY_BINUTILS_MISSING", "OVERLAY_GCC_NO_BINUTILS"))


def ovl_row(comp, state, colour, used, switch, shipped):
    out("      %-10s %s%-5s%s  %-7s %-36s %s" % (comp, colour, state, RST, used, switch, shipped))


def ovl_sub(switch, gives=None):
    """A further switch under a component, and what it gives."""
    if gives is None:
        out("      %-10s %-5s  %-7s %s" % ("", "", "", switch))
    else:
        out("      %-10s %-5s  %-7s %-36s %s" % ("", "", "", switch, gives))


def ovl_note(text, colour=YELLOW):
    out("%32s%s! %s%s" % ("", colour, text, RST))


def work_dir(v):
    """The work dir's tc_vars.overlay.mk against this run: stage0.mk refuses a build that differs."""
    if not v["_TC_VARS_OVERLAY_EXISTED"]:
        return DIM + "no tc_vars.overlay.mk yet: written by the first build" + RST
    changed = v.words("_TC_VARS_OVERLAY_CHANGED")
    if not changed:
        return GREEN + "tc_vars.overlay.mk matches this run" + RST
    was = " ".join("%s %s" % (x.lower(), "ON" if v["TC_%s_OVERLAY_ON" % x] == "TRUE" else "OFF") for x in changed)
    return RED + "tc_vars.overlay.mk was made with " + was + " -- this run differs: make clean first" + RST


def work_dir_row(v):
    """The work dir's row: its label, whether a build may use it, and why."""
    return ("Work dir", not v["_TC_VARS_OVERLAY_CHANGED"],
            "%-21s %s" % (os.path.basename(v["WORK_DIR"]), work_dir(v)))


def no_toolchain(v):
    """What every report says of an arch or a version that does not exist."""
    return "no toolchain/syno-" + v["REPORT_TARGET"] if v["_gate_no_tc"] else ""


def overlay(v):
    if no_toolchain(v):
        out("===>  %s%s%s · %s · overlays: %s" % (BOLD, v["NAME"], RST, v["REPORT_TARGET"], verdict(False) + " (%s)" % no_toolchain(v)))
        return 0
    o = Overlays(v)
    out("===>  %s%s%s · %s · overlays" % (BOLD, v["NAME"], RST, v["REPORT_TARGET"]))
    (syno, shipped), (ovl, items) = toolchain(v)
    rows = [(syno, True, shipped), (ovl, not v["_OVERLAY_VERSIONS_MISSING"], items)]
    if o.any():
        rows.append(work_dir_row(v))
    wide = not all(ok for _, ok, _ in rows)
    for label, ok, text in rows:
        out("      " + marked(label, ok, text, wide))
    if not o.any():
        out("      %sno overlay shipped for this arch%s" % (DIM, RST))
        return 0
    out()
    out("      %s%-10s %-5s  %-7s %-36s %s%s" % (DIM, "component", "state", "used", "switch", "shipped for this arch", RST))
    for comp, name in (("BINUTILS", "binutils"), ("GCC", "gcc")):
        na, on = o.na(comp), o.on(comp)
        ovl_row(name, *o.state(comp), o.version(comp) if on else "-",
                "OVERLAY_%s=%s" % (comp, v["OVERLAY_%s_ASKED" % comp] if na else v["OVERLAY_" + comp]),
                o.newest(comp, o.versions(comp, name)) or "-")
        if on or na or o.missing(comp):
            ovl_sub(o.vswitch(comp))
        if comp == "BINUTILS":
            if on and not v["_ovl_true_BINUTILS"]:
                ovl_note("ON for the gcc overlay: gcc 8.5 drives its as/ld")
            if v["OVERLAY_BINUTILS_MISSING"]:
                ovl_note("requested but this arch ships none")
            if o.missing(comp):
                ovl_note("binutils %s is not available" % o.version(comp), o.state(comp)[1])
        else:
            if o.missing(comp):
                ovl_note("gcc %s is not available" % o.version(comp), o.state(comp)[1])
            if v["OVERLAY_GCC_NO_BINUTILS"]:
                ovl_note("asked without a binutils overlay to drive it: vendor gcc kept")

    on, gccs, used = o.on("RUSTC"), o.rust_gccs(), o.rust_gcc()
    pools = ["gcc %s: %s%s" % (g, o.rust_pool(g), " ◄ used" if on and g == used else "") for g in gccs]
    ovl_row("rustc", *o.state("RUSTC"), o.version("RUSTC") if on else "-",
            "OVERLAY_RUSTC=" + v["OVERLAY_RUSTC"], pools[0] if pools else "-")
    for p in pools[1:9]:
        ovl_sub("", p)
    if on or o.missing("RUSTC"):
        ovl_sub(o.vswitch("RUSTC"))
    # The ld of the rust link: the overlay's for every compile, or for this link alone.
    link = v["RUSTC_LINK_VIA_BINUTILS_OVERLAY"]
    if o.on("BINUTILS"):
        ld = o.version("BINUTILS") + " overlay"
    elif link == "1" and o.shipped("BINUTILS") and not o.missing("BINUTILS"):
        ld = o.version("BINUTILS") + " overlay (rust link only)"
    else:
        ld = v["_ovl_vendor_binutils"] + " vendor"
    ovl_sub("RUSTC_LINK_VIA_BINUTILS_OVERLAY=" + (link or "0"), "binutils " + ld)
    if o.missing("RUSTC"):
        pool = o.version("GCC") if o.on("GCC") else v["TC_GCC"]
        ovl_note("rust %s is not available (built with gcc %s)" % (o.version("RUSTC"), pool), o.state("RUSTC")[1])
    if v["OVERLAY_RUSTC_GCC_FALLBACK"]:
        ovl_note("none built with the gcc overlay: the one built with the vendor gcc is taken")
    return 0


def brief(v):
    """What an arch build starts with: the two rows of toolchain()."""
    if no_toolchain(v):
        start_line("Synology (vendor)", False, no_toolchain(v))
        return 0
    o = Overlays(v)
    (syno, shipped), (ovl, items) = toolchain(v)
    if v["_TC_VARS_OVERLAY_CHANGED"]:
        items += " · " + RED + "work dir made with other overlays: make clean" + RST
    if o.requested_missing():
        items += " · " + YELLOW + "! a requested overlay is not shipped" + RST
    usable = not (v["_OVERLAY_VERSIONS_MISSING"] or v["_TC_VARS_OVERLAY_CHANGED"])
    start_line(syno, True, shipped, wide=not usable)
    start_line(ovl, usable, items, "overlay-" + v["REPORT_TARGET"])
    return 0


if __name__ == "__main__":
    sys.exit(run({"overlay": overlay, "brief": brief}))
