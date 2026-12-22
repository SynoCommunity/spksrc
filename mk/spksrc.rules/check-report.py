#!/usr/bin/env python3
"""spksrc.rules/check-report.py -- prints make check and check-brief (check.mk).

check.mk walks the dependency tree and pipes what the walks found, one tagged line each:
  REQ <pkg> <reason>       a gate the arch fails, anywhere in the tree
  GATE <pkg> <reason>      a gate below the optional dependencies only
  OPTIONAL <tree>/<pkg> <dep> used|refused|unpicked|absent opt|req [taken]
                           what a package's optional dependency came to (dependency-tree.mk);
                           req: the versions of a required alternative; taken: the
                           alternative used over an unpicked one
  SUB <dep> <pkg>...       the gates in a dependency's tree, for one with no gate of its own

Each dependency is printed on a line of its own, its mark before it -- a green check
obtained, a red cross a gate, a grey cross blocked from below or an optional one not
obtained -- and the reason after it. Colours follow SPKSRC_COLOR (logs.mk).
"""

import argparse
import os
import re
import sys

COLOUR = os.environ.get("SPKSRC_COLOR") == "1"


def c(code):
    return "\033[%sm" % code if COLOUR else ""


BOLD, DIM, RED, GREEN, CYAN, RST = c(1), c(2), c(31), c(32), c(36), c(0)
OK, BAD, GREY = GREEN + "✓" + RST, RED + "✗" + RST, DIM + "✗" + RST
RUNTIME = " (a runtime floor: no toolchain can lift it)"


def short(dep):
    return dep[len("cross/"):] if dep.startswith("cross/") else dep


def row(label, text):
    """A report line: the section label in its own column, on its first line only."""
    return "      %-11s %s" % (label, text)


def labels(first):
    """The label for the first line, then none."""
    yield first
    while True:
        yield ""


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


def required(t, root, direct):
    """The package's own gate, the dependencies its Makefile names, the other gates: as
    (mark, name, reason, cause) -- cause False for a dependency blocked from below."""
    own = {}
    for p, r in t.req:
        own.setdefault(p, []).append(r)
    out = [(BAD, root, r, True) for r in own.get(root, [])]
    for d in direct:
        if d in own:
            out += [(BAD, d, r, True) for r in own[d]]
        elif t.sub.get(d):
            out.append((GREY, d, "depends on " + ", ".join(t.sub[d]), False))
        else:
            out.append((OK, d, "", False))
    out += [(BAD, p, r, True) for p, r in t.req if p != root and p not in direct]
    return out


def print_deps(label, deps):
    lab = labels(label)
    for mark, name, reason, cause in deps:
        reason = reason.replace(RUNTIME, " " + DIM + "(runtime floor)" + RST)
        if not reason:
            print(row(next(lab), "%s %s" % (mark, name)))
        else:
            dim = "" if cause or mark == OK else DIM
            print(row(next(lab), "%s %-26s %s%s%s" % (mark, name, dim, reason, RST if dim else "")))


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
            print(row(next(lab), "%s%s %-*s   %s%s%s" % (ind, mark, width - len(ind), dep, DIM, note, RST)))
        else:
            print(row(next(lab), "%s%s %s" % (ind, mark, dep)))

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
            print(row(next(lab), CYAN + p + RST))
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
        print(row(next(lab), "%-*s  %s %-*s%s" % (wv, v, mark, wp, short(p),
                                                    "   " + DIM + "over " + over + RST if over else "")))


def plural(n, word):
    return "%d %s%s" % (n, word, "s" if n > 1 else "")


def check(t, a):
    deps = required(t, a.root, a.direct)
    nreq = len(t.req)
    if nreq:
        blocked = sum(1 for mark, *_ in deps if mark != OK)
        verdict = "%s %sREFUSED%s (%s, %d blocked)" % (BAD, RED, RST, plural(nreq, "gate"), blocked)
    else:
        verdict = "%s %sOK%s" % (OK, GREEN, RST)
    print("===>  %s%s%s · %s · check: %s" % (BOLD, a.name, RST, a.target, verdict))
    print(row("toolchain", a.toolchain))
    if deps:
        print_deps("required", deps)
    else:
        print(row("required", OK + " all met"))
    optional(t, a.root, a.metas)
    versions(t)
    # The meta spks this package builds first, as the required section shows a dependency:
    # each one's tree in detail is its own make check.
    if a.metas:
        print_deps("from metas", [x for x in required(t, "", a.metas) if x[1] in a.metas])
    return 2 if nreq and not os.environ.get("CHECK_INFO") else 0


def brief(t, a):
    """The verdict line an arch build starts with."""
    details = "%sdetails: make check-%s%s" % (DIM, a.target, RST)
    if t.req:
        print("===>  %-10s %s %sREFUSED%s · %s   %s" % ("check", BAD, RED, RST,
                                                       plural(len(t.req), "required gate"), details))
        for p, r in t.req:
            print(row("", "%s %-26s %s" % (BAD, p, r.replace(RUNTIME, " " + DIM + "(runtime floor)" + RST))))
    else:
        left = a.refused
        note = " · %s %s%s optional refused (%s)%s" % (GREY, DIM, len(left), ", ".join(left), RST) if left else ""
        print("===>  %-10s %s %sOK%s%s   %s" % ("check", OK, GREEN, RST, note, details))
    return 0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("mode", choices=["check", "brief"])
    ap.add_argument("--target", required=True, help="<arch>-<tcversion>")
    ap.add_argument("--name", default="")
    ap.add_argument("--root", default="", help="<tree>/<pkg> of the package checked")
    ap.add_argument("--toolchain", default="")
    ap.add_argument("--direct", default="", help="the DEPENDS its Makefile names")
    ap.add_argument("--metas", default="", help="the meta spks it builds first")
    ap.add_argument("--refused", default="", help="its own optional dependencies refused")
    a = ap.parse_args()
    a.direct, a.metas, a.refused = a.direct.split(), a.metas.split(), a.refused.split()
    t = Tree(sys.stdin.read().splitlines())
    return check(t, a) if a.mode == "check" else brief(t, a)


if __name__ == "__main__":
    sys.exit(main())
