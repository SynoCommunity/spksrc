# spksrc.rules/check-optional.awk -- the optional and versions sections of make check.
#
# Input, one tagged line each, in any order:
#   OPTIONAL <tree>/<pkg> <dep> used|refused|unpicked|absent opt|req   (dependency-tree.mk)
#   GATE <dep> <reason>        a gate below the optional dependencies
#   REQ <dep> <reason>         a required gate
# Variables: root (<tree>/<pkg> of the package checked), metas (meta spks, space-separated,
# shown under "from metas" instead), ok bad op (marks), dim cy rst (colours), and meta=1
# when the package is shown as a meta under another's check: its own lines only, indented,
# no label.
#
# Each gate is shown beside what it explains: a refused optional dependency carries its
# reason, and so does one not declared for this arch (absent) -- shown only then -- and a
# version passed over. The gates no line explains come last.

function short(d) { sub(/^cross\//, "", d) ; return d }
function why(d,   r) {
	if (!(d in gate)) return ""
	r = gate[d] ; used_gate[d] = 1
	gsub(/ \(a runtime floor: no toolchain can lift it\)/, " (runtime floor)", r)
	return r
}
function label() { return (meta || nlines++ ? "" : "optional") }
# The notes start in one column: wn, the widest name with its indent.
function line(ind, m, d, note) {
	if (note == "") printf "      %-11s %s%s%s %s\n", label(), ind0, ind, m, d
	else printf "      %-11s %s%s%s %-" (wn - length(ind)) "s   %s%s%s\n", label(), ind0, ind, m, d, dim, note, rst
}
# Shown: used (1), refused (2), unpicked (3), absent (4) only when a gate explains it.
function shown(k, d) { return k != 4 || (d in gate) }
function group(p, ind,   k, s, d, i) {
	for (k = 1 ; k <= 3 ; k++)
		for (i = 1 ; i <= n[p] ; i++) {
			split(ent[p, i], s, SUBSEP) ; d = s[1]
			if (s[2] != k && !(k == 2 && s[2] == 4 && (d in gate))) continue
			if (k == 1) line(ind, ok, short(d), "")
			else if (k == 2) line(ind, op, short(d), why(d))
			else line(ind, " ", short(d), "(not picked: another alternative is)")
		}
}

BEGIN { split(metas, ms, " ") ; for (i in ms) metaspk[ms[i]] = 1 ; ind0 = (meta ? "  " : "") }
NF < 2 { next }
$1 == "GATE" { d = $2 ; $1 = $2 = "" ; gate[d] = substr($0, 3) ; gates[++ng] = d ; next }
$1 == "REQ"  { reqgate[$2] = 1 ; next }
$1 == "OPTIONAL" && $5 == "req" {
	v = $2 ; sub(/^[a-z]+\//, "", v)
	if ($4 == "used") pick[v] = $3 ; else over[v] = over[v] " " $3
	next
}
$1 == "OPTIONAL" && !($2 in metaspk) && (!meta || $2 == root) {
	k = ($4 == "used" ? 1 : ($4 == "refused" ? 2 : ($4 == "unpicked" ? 3 : 4)))
	if (!($2 in n)) pkgs[++np] = $2
	ent[$2, ++n[$2]] = $3 SUBSEP k
}

END {
	# Versions first, so the gates they explain are taken before the leftovers are listed.
	nv = 0 ; wv = 0 ; wp = 0
	if (!meta) for (v in pick) { vs[++nv] = v ; if (length(v) > wv) wv = length(v) ; if (length(short(pick[v])) > wp) wp = length(short(pick[v])) }
	for (i = 2 ; i <= nv ; i++) for (j = i ; j > 1 && vs[j - 1] > vs[j] ; j--) { t = vs[j] ; vs[j] = vs[j - 1] ; vs[j - 1] = t }
	for (i = 1 ; i <= nv ; i++) {
		v = vs[i] ; o = "" ; c = split(over[v], os, " ")
		for (j = 1 ; j <= c ; j++) { r = why(os[j]) ; o = o (o ? ", " : "") short(os[j]) (r != "" ? " (" r ")" : "") }
		vl[i] = sprintf("      %-11s %-" wv "s  %s %-" wp "s%s\n", (i == 1 ? "versions" : ""), v,
		                (pick[v] in reqgate ? bad : ok), short(pick[v]), (o ? "   " dim "over " o rst : ""))
	}

	# The gates no line explains: neither a version passed over nor an optional dependency
	# listed (whose line carries the reason).
	for (p in n) for (j = 1 ; j <= n[p] ; j++) { split(ent[p, j], s, SUBSEP) ; if (!shown(s[2], s[1])) continue
		listed[s[1]] = 1 ; cnt[p]++ ; w = length(short(s[1])) + (p == root ? 0 : 2) ; if (w > wn) wn = w }
	for (i = 1 ; i <= ng ; i++) if (!(gates[i] in used_gate) && !(gates[i] in listed) && !(gates[i] in left)) {
		left[gates[i]] = 1 ; lefts[++nl] = gates[i] ; if (length(short(gates[i])) > wn) wn = length(short(gates[i])) }

	# The root's own, every other package's under its name, then those gates.
	for (i = 1 ; i <= np ; i++) if (pkgs[i] == root) group(root, "")
	for (i = 1 ; i <= np ; i++) if (pkgs[i] != root && cnt[pkgs[i]]) {
		printf "      %-11s %s%s%s\n", label(), cy, pkgs[i], rst
		group(pkgs[i], "  ")
	}
	for (i = 1 ; i <= nl ; i++) line("", op, short(lefts[i]), why(lefts[i]))
	for (i = 1 ; i <= nv ; i++) printf "%s", vl[i]
}
