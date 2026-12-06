# spksrc.rules/check-optional.awk -- the optional and versions sections of make check.
#
# Input, one tagged line each, in any order:
#   OPTIONAL <tree>/<pkg> <dep> used|refused|unpicked|absent opt|req [taken]   (dependency-tree.mk;
#                              taken: the alternative used over an unpicked one)
#   GATE <dep> <reason>        a gate below the optional dependencies
#   REQ <dep> <reason>         a required gate
# Variables: root (<tree>/<pkg> of the package checked), metas (meta spks, space-separated,
# shown under "from metas" instead), ok bad op (marks), dim cy rst (colours), and meta=1
# when the package is shown as a meta under another's check: no labels, every line indented
# by depth levels, versions under a sub-heading.
#
# Each gate is shown beside what it explains: a refused optional dependency carries its
# reason, and so does one not declared for this arch (absent) -- shown only then -- and a
# version passed over. A virtual package with no gate of its own takes its versions'
# (intel-mediasdk-22.5, intel-mediasdk-latest). A gate no line explains is not shown: it
# lies below an entry for other archs (svt-hevc below cross/ffmpeg4 where ffmpeg8 is used).

function short(d) { sub(/^cross\//, "", d) ; return d }
# A gate of d's own, or of its versions: d-<number> or d-latest.
function isver(g, d,   v) { if (index(g, d "-") != 1) return 0 ; v = substr(g, length(d) + 2) ; return v == "latest" || v ~ /^[0-9]/ }
function has_gate(d,   i) { if (d in gate) return 1 ; for (i = 1 ; i <= ng ; i++) if (isver(gates[i], d)) return 1 ; return 0 }
# Its versions' reasons merged clause by clause: for "gcc 4.6.4 < 4.8" and "gcc 4.6.4 < 7.5"
# the lower floor, the one that would let a version build.
function vlt(a, b,   x, y, i, n, m) {
	n = split(a, x, ".") ; m = split(b, y, ".")
	for (i = 1 ; i <= n || i <= m ; i++) if (x[i] + 0 != y[i] + 0) return x[i] + 0 < y[i] + 0
	return 0
}
function why(d,   r, i, j, c, cl, k, key, val, nk, keys, lo) {
	if (d in gate) r = gate[d]
	else {
		for (i = 1 ; i <= ng ; i++) if (isver(gates[i], d)) {
			c = split(gate[gates[i]], cl, ", ")
			for (j = 1 ; j <= c ; j++) {
				k = index(cl[j], " < ") ; key = (k ? substr(cl[j], 1, k - 1) : cl[j])
				val = (k ? substr(cl[j], k + 3) : "")
				if (!(key in lo)) { keys[++nk] = key ; lo[key] = val }
				else if (val != "" && vlt(val, lo[key])) lo[key] = val
			}
		}
		for (j = 1 ; j <= nk ; j++) r = r (r != "" ? ", " : "") keys[j] (lo[keys[j]] != "" ? " < " lo[keys[j]] : "")
	}
	gsub(/ \(a runtime floor: no toolchain can lift it\)/, " (runtime floor)", r)
	return r
}
function or_tree(r) { return (r != "" ? r : "its tree refuses this arch") }
function label() { return (meta || nlines++ ? "" : "optional") }
# The notes start in one column: wn, the widest name with its indent.
function line(ind, m, d, note) {
	if (note == "") printf "      %-11s %s%s%s %s\n", label(), ind0, ind, m, d
	else printf "      %-11s %s%s%s %-" (wn - length(ind)) "s   %s%s%s\n", label(), ind0, ind, m, d, dim, note, rst
}
# An entry not declared for this arch (absent) is not taken here whatever the toolchain: shown
# only when the package refuses the arch itself, with those reasons alone -- the clauses that
# are not a floor ("unsupported arch", "requires a 64-bit architecture"). mesa, which the
# videodriver meta takes on x64 only, then goes unlisted on aarch64 with or without gcc 7.5.
function archwhy(d,   r, c, cl, j) {
	c = split(why(d), cl, ", ")
	for (j = 1 ; j <= c ; j++) if (index(cl[j], " < ") == 0) r = r (r != "" ? ", " : "") cl[j]
	return r
}
# Shown: used (1), refused (2), unpicked (3), absent (4) when the package refuses the arch.
function shown(k, d) { return k != 4 || archwhy(d) != "" }
function group(p, ind,   k, s, d, i) {
	for (k = 1 ; k <= 3 ; k++)
		for (i = 1 ; i <= n[p] ; i++) {
			split(ent[p, i], s, SUBSEP) ; d = s[1]
			if (s[2] != k && !(k == 2 && s[2] == 4 && shown(4, d))) continue
			if (k == 1) line(ind, ok, short(d), "")
			else if (k == 2) line(ind, op, short(d), (s[2] == 4 ? archwhy(d) : or_tree(why(d))))
			else line(ind, " ", short(d), (s[3] != "" ? "(" short(s[3]) " taken instead)" : "(not picked: another alternative is)"))
		}
}

BEGIN { split(metas, ms, " ") ; for (i in ms) metaspk[ms[i]] = 1 ; for (i = 0 ; i < depth ; i++) ind0 = ind0 "  " }
NF < 2 { next }
$1 == "GATE" { d = $2 ; $1 = $2 = "" ; gate[d] = substr($0, 3) ; gates[++ng] = d ; next }
$1 == "REQ"  { reqgate[$2] = 1 ; next }
$1 == "OPTIONAL" && $5 == "req" {
	v = $2 ; sub(/^[a-z]+\//, "", v)
	if ($4 == "used") pick[v] = $3 ; else over[v] = over[v] " " $3
	next
}
$1 == "OPTIONAL" && !($2 in metaspk) {
	k = ($4 == "used" ? 1 : ($4 == "refused" ? 2 : ($4 == "unpicked" ? 3 : 4)))
	if (!($2 in n)) pkgs[++np] = $2
	ent[$2, ++n[$2]] = $3 SUBSEP k SUBSEP $6
}

END {
	# The versions, then the width of the names.
	nv = 0 ; wv = 0 ; wp = 0
	for (v in pick) { vs[++nv] = v ; if (length(v) > wv) wv = length(v) ; if (length(short(pick[v])) > wp) wp = length(short(pick[v])) }
	for (i = 2 ; i <= nv ; i++) for (j = i ; j > 1 && vs[j - 1] > vs[j] ; j--) { t = vs[j] ; vs[j] = vs[j - 1] ; vs[j - 1] = t }
	for (i = 1 ; i <= nv ; i++) {
		v = vs[i] ; o = "" ; c = split(over[v], os, " ")
		for (j = 1 ; j <= c ; j++) { r = why(os[j]) ; o = o (o ? ", " : "") short(os[j]) (r != "" ? " (" r ")" : "") }
		vl[i] = sprintf("      %-11s %s%-" wv "s  %s %-" wp "s%s\n", (i == 1 && !meta ? "versions" : ""), (meta ? ind0 "  " : ""), v,
		                (pick[v] in reqgate ? bad : ok), short(pick[v]), (o ? "   " dim "over " o rst : ""))
	}

	for (p in n) for (j = 1 ; j <= n[p] ; j++) { split(ent[p, j], s, SUBSEP) ; if (!shown(s[2], s[1])) continue
		cnt[p]++ ; w = length(short(s[1])) + (p == root ? 0 : 2) ; if (w > wn) wn = w }

	# The root's own, then every other package's under its name.
	for (i = 1 ; i <= np ; i++) if (pkgs[i] == root) group(root, "")
	for (i = 1 ; i <= np ; i++) if (pkgs[i] != root && cnt[pkgs[i]]) {
		printf "      %-11s %s%s%s%s\n", label(), ind0, cy, pkgs[i], rst
		group(pkgs[i], "  ")
	}
	if (meta && nv) printf "      %-11s %s%sversions%s\n", "", ind0, dim, rst
	for (i = 1 ; i <= nv ; i++) printf "%s", vl[i]
}
