#!/usr/bin/env python3
"""spksrc.common/check.py -- prints the gates an arch fails. Views:

  check   make check: the verdict, then each dependency, marked
  brief   the verdict line an arch build starts with

Beside its variables, rules/check.mk pipes what the walks of the tree found, one line each:
  REQ <pkg> <reason>       a gate the arch fails, anywhere in the tree
  GATE <pkg> <reason>      a gate below the optional dependencies only
  OPTIONAL <tree>/<pkg> <dep> used|refused|unpicked|absent opt|req [taken]
                           what a package's optional dependency came to (dependency-tree.mk);
                           req: the versions of a required alternative; taken: the
                           alternative used over an unpicked one
  FAILED <error>           make's errors, of a walk that stopped on a Makefile
  SUB <dep> <pkg>...       the gates in a dependency's tree, for one with no gate of its own
"""

import re
import sys

from overlay import no_toolchain, toolchain, work_dir_row
from report import BAD, BOLD, CYAN, DIM, GREY, OK, RST, marked, out, run, start_line, verdict

RUNTIME = " (a runtime floor: no toolchain can lift it)"
NO_OVERLAY = "overlay version not available"
OTHER_WORK = "work dir made with other overlays"
UNREAD = "its tree cannot be read"


def short(dep):
    return dep[len("cross/"):] if dep.startswith("cross/") else dep


def labels(first):
    """The label for the first line, then none."""
    yield first
    while True:
        yield ""


def plural(n, word):
    return "%d %s%s" % (n, word, "s" if n > 1 else "")


class Tree:
    def __init__(self, lines):
        self.req = []            # (pkg, reason) in walk order
        self.gate = {}           # pkg -> reason, the optional walk's gates
        self.failed = []         # make's errors, the first being the cause
        self.sub = {}            # dep -> the gates in its tree
        self.pick, self.over = {}, {}   # required alternative -> version used / passed over
        self.opt = {}            # package -> [(dep, state, taken)]
        for line in lines:
            f = line.split()
            if len(f) < 2:
                continue
            tag, rest = f[0], " ".join(f[2:])
            if tag == "FAILED":
                self.failed.append(line.split(None, 1)[1].strip())
            elif tag == "REQ":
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


def refused(v, t):
    """What refuses the arch before any gate."""
    return [why for why, on in ((NO_OVERLAY, v["_OVERLAY_VERSIONS_MISSING"]),
                                (OTHER_WORK, v["_TC_VARS_OVERLAY_CHANGED"]), (UNREAD, t.failed)) if on]


def check_row(label, text):
    return "      %-17s   %s" % (label, text)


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


def failure(t):
    """Make's first error, and the dependency whose walk it stopped."""
    at = next((m[1] for m in (re.search(r"dep-flat-mk-[A-Z_]+?__(\S+?)\]", l) for l in t.failed) if m), "")
    return "%s %-26s %s" % (BAD, at.replace("__", "/"), t.failed[0]) if at else "%s %s" % (BAD, t.failed[0])


def check(v):
    t = Tree(v.walk)
    title = "===>  %s%s%s · %s · check: " % (BOLD, v["NAME"], RST, v["REPORT_TARGET"])
    if no_toolchain(v):
        out(title + verdict(False) + " (%s)" % no_toolchain(v))
        return 2
    root, direct, metas = v["_gate_root"], v.words("_gate_direct"), v.words("_gate_meta_spks")
    deps = required(t, root, direct)
    nreq, unavailable, why = len(t.req), v["_OVERLAY_VERSIONS_MISSING"], refused(v, t)
    bad = bool(nreq or why)
    if bad:
        if nreq:
            why += [plural(nreq, "gate"), "%d blocked" % sum(1 for mark, *_ in deps if mark != OK)]
        result = verdict(False) + " (%s)" % ", ".join(why)
    else:
        result = verdict(True)
    out(title + result)
    (syno, shipped), (ovl, items) = toolchain(v)
    rows = [(syno, True, shipped), (ovl, not unavailable, items)]
    if v["_TC_VARS_OVERLAY_CHANGED"]:
        rows.append(work_dir_row(v))
    wide = not all(ok for _, ok, _ in rows)
    for label, ok, text in rows:
        out("      " + marked(label, ok, text, wide))
    # The walk stopped there: what it did not reach has no verdict.
    if t.failed:
        out(check_row("required", failure(t)))
        return 2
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
    return 2 if bad else 0


def brief(v):
    """The verdict, last of what an arch build starts with. 0 when the arch is accepted."""
    if no_toolchain(v):
        return 2
    t = Tree(v.walk)
    details = "check-" + v["REPORT_TARGET"]
    why = refused(v, t)
    if t.req:
        why.append(plural(len(t.req), "required gate"))
    if why:
        start_line("Dependency checks", False, ", ".join(why), details)
        if t.failed:
            out(check_row("", failure(t)))
        for p, r in t.req:
            out(check_row("", "%s %-26s %s" % (BAD, p, r.replace(RUNTIME, " " + DIM + "(runtime floor)" + RST))))
    else:
        left = v.words("_gate_refused")
        note = "%s %s%s optional refused (%s)%s" % (GREY, DIM, len(left), ", ".join(left), RST) if left else ""
        start_line("Dependency checks", True, note, details)
    return 2 if why else 0


if __name__ == "__main__":
    sys.exit(run({"check": check, "brief": brief}))
