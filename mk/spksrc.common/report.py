#!/usr/bin/env python3
"""spksrc.common/report.py -- prints make overlay and check, and the two lines an arch
build starts with (overlay-brief, check-brief).

make decides; this only prints. It pipes, one line each:
  VAR <name>=<value>       a make variable (help.mk, overlay.mk, check.mk say which)
and for check, what the walks of the tree found:
  REQ <pkg> <reason>       a gate the arch fails, anywhere in the tree
  GATE <pkg> <reason>      a gate below the optional dependencies only
  OPTIONAL <tree>/<pkg> <dep> used|refused|unpicked|absent opt|req [taken]
                           what a package's optional dependency came to (dependency-tree.mk);
                           req: the versions of a required alternative; taken: the
                           alternative used over an unpicked one
  SUB <dep> <pkg>...       the gates in a dependency's tree, for one with no gate of its own

Colours follow SPKSRC_COLOR, which the first make of a run decides (logs.mk).
"""

import os
import re
import sys

COLOUR = os.environ.get("SPKSRC_COLOR") == "1"


def c(code):
    return "\033[%sm" % code if COLOUR else ""


BOLD, DIM, RED, GREEN, YELLOW, CYAN, RST = c(1), c(2), c(31), c(32), c(33), c(36), c(0)
OK, BAD, GREY = GREEN + "✓" + RST, RED + "✗" + RST, DIM + "✗" + RST
RUNTIME = " (a runtime floor: no toolchain can lift it)"


def out(text=""):
    sys.stdout.write(text + "\n")


def bold(on, text):
    return BOLD + text + RST if on else text


def short(dep):
    return dep[len("cross/"):] if dep.startswith("cross/") else dep


def labels(first):
    """The label for the first line, then none."""
    yield first
    while True:
        yield ""


def plural(n, word):
    return "%d %s%s" % (n, word, "s" if n > 1 else "")


class Input:
    """What make piped: its variables (V), and the walk lines for check."""

    def __init__(self, lines):
        self.var, self.walk = {}, []
        for line in lines:
            if line.startswith("VAR "):
                k, _, v = line[4:].partition("=")
                self.var[k] = v.strip()
            else:
                self.walk.append(line)

    def __getitem__(self, k):
        return self.var.get(k, "")

    def words(self, k):
        return self[k].split()


# ---- the toolchain line, shared by overlay and check ----------------------------------

def toolchain_base(v):
    """gcc, glibc, kernel: what an overlay provides in bold -- gcc only where a build takes
    the overlay's (TC_GCC no longer the vendor's)."""
    gcc_used = v["TC_GCC_VENDOR"] and v["TC_GCC"] != v["TC_GCC_VENDOR"]
    return "%s · glibc %s · kernel %s" % (bold(gcc_used, "gcc " + v["TC_GCC"]), v["TC_GLIBC"], v["TC_KERNEL"])


def toolchain(v):
    line = toolchain_base(v)
    if v["TC_BINUTILS"]:
        line += " · " + bold(v["_OVERLAY_BINUTILS_ON"], "binutils " + v["TC_BINUTILS"])
    if v["TC_RUSTC"] and v["TC_RUSTC"] != "stable":
        line += " · " + bold(v["_OVERLAY_RUSTC_ON"], "rustc " + v["TC_RUSTC"])
    return line


# ---- make overlay, overlay-brief ------------------------------------------------------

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
        return any(v[k] for k in ("OVERLAY_BINUTILS_MISSING", "OVERLAY_BINUTILS_VERSION_MISSING",
                                  "OVERLAY_GCC_VERSION_MISSING", "OVERLAY_GCC_NO_BINUTILS",
                                  "OVERLAY_RUSTC_VERSION_MISSING"))


def ovl_row(comp, state, colour, used, switch, shipped):
    out("      %-10s %s%-5s%s  %-7s %-36s %s" % (comp, colour, state, RST, used, switch, shipped))


def ovl_sub(switch, gives=None):
    """A further switch under a component, and what it gives."""
    if gives is None:
        out("      %-10s %-5s  %-7s %s" % ("", "", "", switch))
    else:
        out("      %-10s %-5s  %-7s %-36s %s" % ("", "", "", switch, gives))


def ovl_note(text):
    out("%32s%s! %s%s" % ("", YELLOW, text, RST))


def work_dir(v):
    """The work dir's tc_vars.overlay.mk against this run: stage0.mk stops a build that differs."""
    if not v["_TC_VARS_OVERLAY_EXISTED"]:
        return DIM + "no tc_vars.overlay.mk yet: written by the first build" + RST
    changed = v.words("_TC_VARS_OVERLAY_CHANGED")
    if not changed:
        return GREEN + "tc_vars.overlay.mk matches this run" + RST
    was = " ".join("%s %s" % (x.lower(), "ON" if v["TC_OVERLAY_%s_ON" % x] == "TRUE" else "OFF") for x in changed)
    return RED + "tc_vars.overlay.mk was made with " + was + " -- this run differs: make clean first" + RST


def overlay(v):
    o = Overlays(v)
    out("===>  %s%s%s · %s · overlays" % (BOLD, v["NAME"], RST, v["REPORT_TARGET"]))
    if not o.any():
        out("      %snone shipped for this arch%s" % (DIM, RST))
        return 0
    out("      %-10s %-21s %s" % ("work dir", os.path.basename(v["WORK_DIR"]), work_dir(v)))
    out("      %-10s %s" % ("toolchain", toolchain(v)))
    out()
    out("      %s%-10s %-5s  %-7s %-36s %s%s" % (DIM, "component", "state", "used", "switch", "shipped for this arch", RST))
    for comp, name in (("BINUTILS", "binutils"), ("GCC", "gcc")):
        na, on = o.na(comp), o.on(comp)
        live = on and not na
        ovl_row(name, "N/A" if na else "ON" if on else "OFF", GREEN if live else DIM,
                o.version(comp) if live else "-",
                "OVERLAY_%s=%s" % (comp, v["OVERLAY_%s_ASKED" % comp] if na else v["OVERLAY_" + comp]),
                o.newest(comp, o.versions(comp, name)) or "none")
        if on or na or o.missing(comp):
            ovl_sub(o.vswitch(comp))
        if comp == "BINUTILS":
            if on and not v["_ovl_true_BINUTILS"]:
                ovl_note("ON for the gcc overlay: gcc 8.5 drives its as/ld")
            if v["OVERLAY_BINUTILS_MISSING"]:
                ovl_note("requested but this arch ships none")
            if o.missing(comp):
                ovl_note("binutils %s is not available" % o.version(comp))
        else:
            if o.missing(comp):
                ovl_note("gcc %s is not available" % o.version(comp))
            if v["OVERLAY_GCC_NO_BINUTILS"]:
                ovl_note("asked without a binutils overlay to drive it: vendor gcc kept")

    on, gccs, used = o.on("RUSTC"), o.rust_gccs(), o.rust_gcc()
    pools = ["gcc %s: %s%s" % (g, o.rust_pool(g), " ◄ used" if on and g == used else "") for g in gccs]
    ovl_row("rustc", "ON" if on else "OFF", GREEN if on else DIM, o.version("RUSTC") if on else "-",
            "OVERLAY_RUSTC=" + v["OVERLAY_RUSTC"], pools[0] if pools else "none")
    for p in pools[1:9]:
        ovl_sub("", p)
    if on or o.missing("RUSTC"):
        ovl_sub(o.vswitch("RUSTC"))
    link = v["RUSTC_LINK_VIA_BINUTILS_OVERLAY"]
    ovl_sub("RUSTC_LINK_VIA_BINUTILS_OVERLAY=" + (link or "0"),
            "binutils " + (o.version("BINUTILS") + " overlay" if link == "1" else v["_ovl_vendor_binutils"] + " vendor"))
    if o.missing("RUSTC"):
        pool = o.version("GCC") if o.on("GCC") else v["TC_GCC"]
        ovl_note("rust %s is not available (built with gcc %s)" % (o.version("RUSTC"), pool))
    if v["OVERLAY_RUSTC_GCC_FALLBACK"]:
        ovl_note("none built with the gcc overlay: the one built with the vendor gcc is taken")
    return 0


def overlay_brief(v):
    """The toolchain, then each overlay -- green when on, grey when off, yellow for a
    fallback, red when the work dir would stop the build."""
    o = Overlays(v)
    out("===>  %s%s%s %s   %s" % (BOLD, v["NAME"], RST, v["REPORT_TARGET"], toolchain_base(v)))
    if not o.any():
        out("===>  %-10s %snone for this arch%s" % ("overlays", DIM, RST))
        return 0
    items = []
    for comp, name in (("BINUTILS", "binutils"), ("GCC", "gcc")):
        if o.shipped(comp):
            items.append(DIM + name + " N/A" + RST if o.na(comp) else
                         GREEN + name + " " + o.version(comp) + RST if o.on(comp) else DIM + name + " OFF" + RST)
    if o.shipped("RUSTC"):
        if not o.on("RUSTC"):
            items.append(DIM + "rustc OFF" + RST)
        elif v["OVERLAY_RUSTC_GCC_FALLBACK"]:
            items.append("%srustc %s (built with vendor gcc %s)%s" % (YELLOW, o.version("RUSTC"), o.rust_gcc(), RST))
        else:
            items.append(GREEN + "rustc " + o.version("RUSTC") + RST)
    if v["_TC_VARS_OVERLAY_CHANGED"]:
        items.append(RED + "work dir made with other overlays: make clean" + RST)
    if o.requested_missing():
        items.append(YELLOW + "! a requested overlay is not shipped" + RST)
    out("===>  %-10s %s   %sdetails: make overlay-%s%s" % ("overlays", " · ".join(items), DIM, v["REPORT_TARGET"], RST))
    return 0


# ---- make check, check-brief ----------------------------------------------------------

class Tree:
    def __init__(self, lines):
        self.req = []            # (pkg, reason) in walk order
        self.gate = {}           # pkg -> reason, the optional walk's gates
        self.sub = {}            # dep -> the gates in its tree
        self.pick, self.over = {}, {}   # required alternative -> version used / passed over
        self.opt = {}            # package -> [(dep, state, taken)]
        for line in lines:
            f = line.split()
            if len(f) < 2:
                continue
            tag, rest = f[0], " ".join(f[2:])
            if tag == "REQ":
                self.req.append((f[1], rest))
            elif tag == "GATE":
                self.gate[f[1]] = rest
            elif tag == "SUB":
                self.sub[f[1]] = f[2:]
            elif tag == "OPTIONAL" and len(f) >= 5:
                pkg, dep, state, kind = f[1], f[2], f[3], f[4]
                if kind == "req":
                    alt = pkg.split("/", 1)[-1]
                    if state == "used":
                        self.pick[alt] = dep
                    else:
                        self.over.setdefault(alt, []).append(dep)
                else:
                    self.opt.setdefault(pkg, []).append((dep, state, f[5] if len(f) > 5 else ""))
        self.reqpkgs = {p for p, _ in self.req}

    # A virtual package with no gate of its own takes its versions' (d-<number>, d-latest),
    # merged clause by clause: of "gcc 4.6.4 < 4.8" and "gcc 4.6.4 < 7.5", the lower floor.
    def why(self, dep):
        if dep in self.gate:
            reason = self.gate[dep]
        else:
            lows = {}
            for g, r in self.gate.items():
                if not is_version(g, dep):
                    continue
                for clause in r.split(", "):
                    key, _, floor = clause.partition(" < ")
                    if key not in lows or (floor and vlt(floor, lows[key])):
                        lows[key] = floor
            reason = ", ".join(k + (" < " + v if v else "") for k, v in lows.items())
        return reason.replace(RUNTIME, " (runtime floor)")

    # Not declared for this arch: only the clauses that are not a floor, which no toolchain
    # lifts ("unsupported arch"). Empty -- and the entry not shown -- otherwise.
    def arch_why(self, dep):
        return ", ".join(cl for cl in self.why(dep).split(", ") if cl and " < " not in cl)


def is_version(gate, dep):
    if not gate.startswith(dep + "-"):
        return False
    v = gate[len(dep) + 1:]
    return v == "latest" or v[:1].isdigit()


def vlt(a, b):
    num = lambda s: int(re.match(r"\d*", s).group() or 0)
    x, y = a.split("."), b.split(".")
    for i in range(max(len(x), len(y))):
        xi, yi = num(x[i]) if i < len(x) else 0, num(y[i]) if i < len(y) else 0
        if xi != yi:
            return xi < yi
    return False


def check_row(label, text):
    return "      %-11s %s" % (label, text)


def required(t, root, direct):
    """The package's own gate, the dependencies its Makefile names, the other gates: as
    (mark, name, reason, cause) -- cause False for a dependency blocked from below."""
    own = {}
    for p, r in t.req:
        own.setdefault(p, []).append(r)
    rows = [(BAD, root, r, True) for r in own.get(root, [])]
    for d in direct:
        if d in own:
            rows += [(BAD, d, r, True) for r in own[d]]
        elif t.sub.get(d):
            rows.append((GREY, d, "depends on " + ", ".join(t.sub[d]), False))
        else:
            rows.append((OK, d, "", False))
    rows += [(BAD, p, r, True) for p, r in t.req if p != root and p not in direct]
    return rows


def print_deps(label, deps):
    lab = labels(label)
    for mark, name, reason, cause in deps:
        reason = reason.replace(RUNTIME, " " + DIM + "(runtime floor)" + RST)
        if not reason:
            out(check_row(next(lab), "%s %s" % (mark, name)))
        else:
            dim = "" if cause or mark == OK else DIM
            out(check_row(next(lab), "%s %-26s %s%s%s" % (mark, name, dim, reason, RST if dim else "")))


def optional(t, root, metas):
    """Every package's optional dependencies, the root's first, the others under their name:
    used, refused (with the reason), not picked (the alternative taken instead)."""
    groups = {p: e for p, e in t.opt.items() if p not in metas}

    def shown(dep, state):
        return state != "absent" or t.arch_why(dep)

    width = max([len(short(d)) + (0 if p == root else 2)
                 for p, e in groups.items() for d, s, _ in e if shown(d, s)] or [0])
    lab = labels("optional")

    def line(ind, mark, dep, note=""):
        if note:
            out(check_row(next(lab), "%s%s %-*s   %s%s%s" % (ind, mark, width - len(ind), dep, DIM, note, RST)))
        else:
            out(check_row(next(lab), "%s%s %s" % (ind, mark, dep)))

    def group(entries, ind):
        for d, s, _ in entries:
            if s == "used":
                line(ind, OK, short(d))
        for d, s, _ in entries:
            if s == "refused":
                line(ind, GREY, short(d), t.why(d) or "its tree refuses this arch")
            elif s == "absent" and shown(d, s):
                line(ind, GREY, short(d), t.arch_why(d))
        for d, s, taken in entries:
            if s == "unpicked":
                line(ind, " ", short(d), "(%s taken instead)" % short(taken) if taken
                     else "(not picked: another alternative is)")

    if root in groups:
        group(groups[root], "")
    for p, entries in groups.items():
        if p != root and any(shown(d, s) for d, s, _ in entries):
            out(check_row(next(lab), CYAN + p + RST))
            group(entries, "  ")


def versions(t):
    """The version picked for each required alternative, and why the others lost."""
    if not t.pick:
        return
    wv = max(len(v) for v in t.pick)
    wp = max(len(short(p)) for p in t.pick.values())
    lab = labels("versions")
    for v in sorted(t.pick):
        p = t.pick[v]
        over = ", ".join(short(o) + (" (%s)" % t.why(o) if t.why(o) else "") for o in t.over.get(v, []))
        mark = BAD if p in t.reqpkgs else OK
        out(check_row(next(lab), "%-*s  %s %-*s%s" % (wv, v, mark, wp, short(p),
                                                      "   " + DIM + "over " + over + RST if over else "")))


def check(v, t):
    root, direct, metas = v["_gate_root"], v.words("_gate_direct"), v.words("_gate_meta_spks")
    deps = required(t, root, direct)
    nreq = len(t.req)
    if nreq:
        blocked = sum(1 for mark, *_ in deps if mark != OK)
        verdict = "%s %sREFUSED%s (%s, %d blocked)" % (BAD, RED, RST, plural(nreq, "gate"), blocked)
    else:
        verdict = "%s %sOK%s" % (OK, GREEN, RST)
    out("===>  %s%s%s · %s · check: %s" % (BOLD, v["NAME"], RST, v["REPORT_TARGET"], verdict))
    out(check_row("toolchain", toolchain(v)))
    if deps:
        print_deps("required", deps)
    else:
        out(check_row("required", OK + " all met"))
    optional(t, root, metas)
    versions(t)
    # The meta spks this package builds first, as the required section shows a dependency:
    # each one's tree in detail is its own make check.
    if metas:
        print_deps("from metas", [x for x in required(t, "", metas) if x[1] in metas])
    return 2 if nreq and not v["CHECK_INFO"] else 0


def check_brief(v, t):
    """The verdict line an arch build starts with."""
    details = "%sdetails: make check-%s%s" % (DIM, v["REPORT_TARGET"], RST)
    if t.req:
        out("===>  %-10s %s %sREFUSED%s · %s   %s" % ("check", BAD, RED, RST,
                                                     plural(len(t.req), "required gate"), details))
        for p, r in t.req:
            out(check_row("", "%s %-26s %s" % (BAD, p, r.replace(RUNTIME, " " + DIM + "(runtime floor)" + RST))))
    else:
        left = v.words("_gate_refused")
        note = " · %s %s%s optional refused (%s)%s" % (GREY, DIM, len(left), ", ".join(left), RST) if left else ""
        out("===>  %-10s %s %sOK%s%s   %s" % ("check", OK, GREEN, RST, note, details))
    return 0


MODES = {"overlay": overlay, "overlay-brief": overlay_brief}
WALK_MODES = {"check": check, "check-brief": check_brief}


def main():
    mode = sys.argv[1]
    data = Input(sys.stdin.read().splitlines())
    if mode in WALK_MODES:
        return WALK_MODES[mode](data, Tree(data.walk))
    return MODES[mode](data)


if __name__ == "__main__":
    sys.exit(main())
