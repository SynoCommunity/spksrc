###############################################################################
# spksrc.rules/check.mk
#
# make check / check-<arch>-<tcvers>: the capability gates an arch fails across the
# dependency tree, in detail. check-brief: the verdict in one line, which an arch build
# starts with (supported.mk). Included by supported.mk.
###############################################################################

# One walk of the tree. The grep is not redundant with the sed inside dependency-unsupported:
# stage0's bootstrap notice is an $(info) from the sub-make's PARSE, outside that pipe.
_gate_walk = DEPENDENCY_WALK=1 $(MAKE) --no-print-directory -s dependency-unsupported \
                 ARCH=$(ARCH) TCVERSION=$(TCVERSION) 2>/dev/null \
                 | grep -E '^(cross|driver|spk|diyspk|native|python|kernel)/'

# Required is the walk an arch context already defines, read raw with REPORT_OPTIONAL: each
# package in it also says what its own OPTIONAL_DEPENDS came to. Optional is what a second
# walk adds when OPTIONAL_DEPENDS are followed too, but for what a meta adds there (its
# whole-arch superset, which the meta provides). A set difference, not a label carried down
# the walk: a package under both a required and an optional parent is required.
_gate_walks = raw=$$(DEPENDENCY_WALK=1 $(MAKE) --no-print-directory -s dependency-flat-raw \
	                 REPORT_UNSUPPORTED=1 REPORT_OPTIONAL=1 ARCH=$(ARCH) TCVERSION=$(TCVERSION) 2>/dev/null) ; \
	req=$$(echo "$$raw" | sed -n 's/^UNSUPPORTED //p' | grep -E '^(cross|driver|spk|diyspk|native|python|kernel)/' | sort -u) ; \
	optl=$$(echo "$$raw" | grep '^OPTIONAL ' | sort -u) ; \
	all=$$(WALK_OPTIONAL_DEPENDS=1 DEPENDENCY_WALK=1 $(MAKE) --no-print-directory -s dependency-unsupported \
	         ARCH=$(ARCH) TCVERSION=$(TCVERSION) $(if $(strip $(META_OPTIONAL_DEPENDS)),EXCLUDE_DEPENDS="$(strip $(META_OPTIONAL_DEPENDS))") 2>/dev/null \
	       | grep -E '^(cross|driver|spk|diyspk|native|python|kernel)/') ; \
	opt=$$(comm -13 <(echo "$$req") <(echo "$$all")) ; \
	nreq=$$(echo "$$req" | grep -c .) ; nopt=$$(echo "$$opt" | grep -c .)

# The meta spks a package builds first: their own lists are what "from metas" shows.
_gate_meta_spks = $(foreach n,$(META_NAMESPACES),spk/$($(n)_PACKAGE))

# The required alternatives (virtual packages), one line each: the version picked -- ✗ when
# it is a required gate itself, no alternative being left -- and those passed over.
_gate_versions = awk '$$5 == "req" { v = $$2 ; sub(/^[a-z]+\//, "", v) ; d = $$3 ; sub(/^cross\//, "", d) ; \
	   if ($$4 == "used") pick[v] = d ; else over[v] = over[v] (over[v] ? ", " : "") d } \
	 END { for (v in pick) printf "%s\t%s\t%s\n", v, pick[v], over[v] }' | sort \
	| awk -F '\t' -v ok='$(_mk_ok)' -v bad='$(_mk_bad)' -v gates=" $$(echo $$req | tr ' ' '\n' | grep '/') " \
	         -v dim='$(C_DIM)' -v rst='$(C_RESET)' \
	'{ gsub(/\n/, " ", gates) ; m = (index(gates " ", " cross/" $$2 " ") ? bad : ok) ; \
	   printf "      %-11s %-16s %s %-22s%s\n", (NR == 1 ? "versions" : ""), $$1, m, $$2, ($$3 ? " " dim "over " $$3 rst : "") }'

# What each package's optional dependencies came to, one per line: the package's own under
# "optional", every other package's under its name; ✓ used, ○ refused, unmarked when another
# alternative was picked. Required alternatives go to "versions", meta spks to "from metas".
_gate_optl = awk '$$5 == "opt"' | grep -v -E ' ($(subst $(space),|,$(strip $(_gate_meta_spks) _none_))) ' \
	| awk -v root='$(_SPKSRC_TREE)/$(notdir $(CURDIR))' '{ d = $$3 ; sub(/^cross\//, "", d) ; \
	   printf "%s\t%d\t%s\t%s\t%s\n", ($$2 == root ? "0" : "1" $$2), ($$4 == "used" ? 1 : ($$4 == "refused" ? 2 : 3)), $$2, d, $$4 }' \
	| sort | awk -F '\t' -v root='$(_SPKSRC_TREE)/$(notdir $(CURDIR))' -v ok='$(_mk_ok)' -v op='$(_mk_opt)' \
	         -v dim='$(C_DIM)' -v cy='$(C_CYAN)' -v rst='$(C_RESET)' \
	'{ if ($$3 != cur) { cur = $$3 ; ind = "" ; \
	      if ($$3 != root) { printf "      %-11s %s%s%s\n", (n++ ? "" : "optional"), cy, $$3, rst ; ind = "  " } } \
	   m = ($$5 == "used" ? ok : ($$5 == "refused" ? op : " ")) ; \
	   note = ($$5 == "unpicked" ? "   " dim "(not picked: another alternative is)" rst : "") ; \
	   printf "      %-11s %s%s %s%s\n", (n++ ? "" : "optional"), ind, m, $$4, note }'

# Package in a column of its own, reason after it, the runtime-floor remark shortened and dimmed.
# $(1) the mark before each package; the shell's lbl names the first row.
_gate_fmt = awk -v mark='$(1)' -v lbl="$$lbl" -v dim='$(C_DIM)' -v rst='$(C_RESET)' \
	'{ p = $$1 ; $$1 = "" ; r = substr($$0, 2) ; \
	   gsub(/ \(a runtime floor: no toolchain can lift it\)/, " " dim "(runtime floor)" rst, r) ; \
	   printf "      %-11s %s%-26s %s\n", (NR == 1 ? lbl : ""), mark, p, r }'

# The toolchain the floors were compared against.
_gate_toolchain = gcc $(TC_GCC)$(if $(_OVERLAY_GCC_ON),$(if $(TC_GCC_VENDOR), (overlay; vendor $(TC_GCC_VENDOR)), (overlay))) · glibc $(TC_GLIBC) · kernel $(TC_KERNEL)$(if $(TC_BINUTILS), · binutils $(TC_BINUTILS))$(if $(filter-out stable,$(TC_RUSTC)), · rustc $(TC_RUSTC))

# This package's own optional dependencies its tree refuses, the count check-brief gives:
# depend.mk's verdict 0, but for what a meta spk adds there (META_OPTIONAL_DEPENDS).
_gate_refused = $(patsubst cross/%,%,$(foreach p,$(sort $(filter-out $(DEPENDS) $(META_OPTIONAL_DEPENDS),$(OPTIONAL_DEPENDS))),$(if $(filter 0,$(_ODEP_OK_$(subst /,__,$(p)))),$(p))))

# A mark before each dependency: obtained, blocking, optional not obtained.
_mk_ok       = $(C_GREEN)✓$(C_RESET)
_mk_bad      = $(C_RED)✗$(C_RESET)
_mk_opt      = $(C_ORANGE)○$(C_RESET)
# One dependency per line, its mark before it: $(call _gate_lines,<label>,<mark>,<names>,<note>),
# the label on the first line only, the note after each name.
_gate_lines  = $(foreach p,$(3),printf "      %-11s %s %s%s\n" "$(if $(filter $(p),$(firstword $(3))),$(1))" "$(2)" "$(p)" "$(if $(4),   $(C_DIM)$(4)$(C_RESET))" ;)

# Every capability gate in the dependency tree that this arch fails, or nothing when it
# builds. Pure diagnostic: reads the declared floors across the tree, extracts no toolchain.
.PHONY: check
check: SHELL:=/bin/bash
check:  ## Report the capability gates ARCH/TCVERSION fails (see also check-<arch>-<vers>)
	@$(_gate_walks) ; \
	if [ $$nreq -gt 0 ] ; then \
	   v="$(_mk_bad) $(C_RED)REFUSED$(C_RESET) ($$nreq required gate$$([ $$nreq -gt 1 ] && echo s))" ; \
	else \
	   v="$(_mk_ok) $(C_GREEN)OK$(C_RESET)" ; \
	fi ; \
	printf "===>  %s%s%s · %s · check: %s\n" "$(C_BOLD)" "$(NAME)" "$(C_RESET)" "$(ARCH)-$(TCVERSION)" "$$v" ; \
	printf "      %-11s %s\n" "toolchain" "$(_gate_toolchain)" ; \
	if [ $$nreq -gt 0 ] ; then \
	   echo "$$req" | { lbl=required ; $(call _gate_fmt,$(_mk_bad) ) ; } ; \
	else \
	   printf "      %-11s %s all met\n" "required" "$(_mk_ok)" ; \
	fi ; \
	optout=$$(echo "$$optl" | $(_gate_optl)) ; \
	[ -z "$$optout" ] || echo "$$optout" ; \
	if [ $$nopt -gt 0 ] ; then \
	   printf "      %-11s %s%s%s\n" "$$([ -n "$$optout" ] || echo optional)" "$(C_DIM)" "gates below the optional dependencies:" "$(C_RESET)" ; \
	   echo "$$opt" | { lbl= ; $(call _gate_fmt,$(_mk_opt) ) ; } ; \
	fi ; \
	echo "$$optl" | $(_gate_versions) ; \
	$(foreach n,$(sort $(META_NAMESPACES)),\
	   printf "      %-11s %s%s%s%s\n" "$(if $(filter $(n),$(firstword $(sort $(META_NAMESPACES)))),from metas)" "$(C_CYAN)" "$($(n)_PACKAGE)" "$(C_RESET)" "$(if $($(n)_DEPENDS),,   $(C_DIM)nothing on this arch$(C_RESET))" ; \
	   $(call _gate_lines,,$(_mk_ok),$(patsubst cross/%,%,$(sort $($(n)_DEPENDS))))) true

# The goal-shaped form, for symmetry with arch-<arch>-<vers>. Carries the pair in the goal
# rather than in variables, so the parse it runs under has no ARCH to be refused for.
check-%:
	@$(MAKE) --no-print-directory check \
	    ARCH=$(firstword $(subst -, ,$*)) TCVERSION=$(lastword $(subst -, ,$*))

# The verdict line an arch build starts with: OK and the optional dependencies its tree
# refuses, or the gates that refuse the build, which it is about to stop on. Only the
# required walk: one tree, not two.
.PHONY: check-brief
check-brief: SHELL:=/bin/bash
check-brief:
	@req=$$($(_gate_walk)) ; nreq=$$(echo "$$req" | grep -c .) ; \
	left="$(_gate_refused)" ; \
	if [ $$nreq -gt 0 ] ; then \
	   printf "===>  %-10s %s %sREFUSED%s · %s required gate%s   %sdetails: make check-%s%s\n" "check" "$(_mk_bad)" "$(C_RED)" "$(C_RESET)" "$$nreq" "$$([ $$nreq -gt 1 ] && echo s)" "$(C_DIM)" "$(ARCH)-$(TCVERSION)" "$(C_RESET)" ; \
	   echo "$$req" | { lbl= ; $(call _gate_fmt,$(_mk_bad) ) ; } ; \
	else \
	   printf "===>  %-10s %s %sOK%s%s   %sdetails: make check-%s%s\n" "check" "$(_mk_ok)" "$(C_GREEN)" "$(C_RESET)" \
	      "$${left:+ · $(_mk_opt) $(C_ORANGE)$$(echo $$left | wc -w) optional refused ($$(echo $$left | sed 's/ /, /g'))$(C_RESET)}" \
	      "$(C_DIM)" "$(ARCH)-$(TCVERSION)" "$(C_RESET)" ; \
	fi
