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

# The meta spks a package builds first: their trees are shown under "from metas", each by
# its own check-as-meta, and left out of this package's sections with what they provide
# (<NS>_DEPENDS, cross/ffmpeg8 for the ffmpeg meta), which the build does not make here
# either. Not the package itself: spk/ffmpeg8 includes the ffmpeg meta, which names it.
# A meta an outer check already shows (CHECK_SHOWN) is left out but not shown again.
_gate_meta_all  = $(sort $(foreach n,$(META_NAMESPACES),$(if $(filter $(call tree)/$(notdir $(CURDIR)),spk/$($(n)_PACKAGE)),,$(n))))
_gate_meta_spks = $(foreach n,$(_gate_meta_all),spk/$($(n)_PACKAGE))
_gate_meta_ns   = $(foreach n,$(_gate_meta_all),$(if $(filter spk/$($(n)_PACKAGE),$(CHECK_SHOWN)),,$(n)))
_gate_excl      = $(strip $(EXCLUDE_DEPENDS) $(_gate_meta_spks) $(foreach n,$(_gate_meta_all),$($(n)_DEPENDS)))
# What the metas add to OPTIONAL_DEPENDS, their whole-arch supersets: not followed by the
# optional walk. But for the package's own namespace, which is its tree.
_gate_meta_opt  = $(filter-out $(foreach n,$(filter-out $(_gate_meta_all),$(META_NAMESPACES)),$($(n)_DEPENDS)),$(META_OPTIONAL_DEPENDS))

# Required is the walk an arch context already defines, the whole tree: a meta that refuses
# the arch refuses the build. The tree without the metas is then read again, raw with
# REPORT_OPTIONAL: each package in it says what its own OPTIONAL_DEPENDS came to. Optional
# is what a third walk adds when OPTIONAL_DEPENDS are followed too, neither into the metas
# nor into what they add (META_OPTIONAL_DEPENDS). A set difference, not a label carried
# down the walk: a package under both a required and an optional parent is required.
_gate_walks = req=$$($(_gate_walk) | sort -u) ; \
	optl=$$(DEPENDENCY_WALK=1 $(MAKE) --no-print-directory -s dependency-flat-raw REPORT_OPTIONAL=1 \
	          ARCH=$(ARCH) TCVERSION=$(TCVERSION) EXCLUDE_DEPENDS="$(_gate_excl)" 2>/dev/null | grep '^OPTIONAL ' | sort -u) ; \
	all=$$(WALK_OPTIONAL_DEPENDS=1 DEPENDENCY_WALK=1 $(MAKE) --no-print-directory -s dependency-unsupported \
	         ARCH=$(ARCH) TCVERSION=$(TCVERSION) EXCLUDE_DEPENDS="$(strip $(_gate_excl) $(_gate_meta_opt))" 2>/dev/null \
	       | grep -E '^(cross|driver|spk|diyspk|native|python|kernel)/' | sort -u) ; \
	opt=$$(comm -13 <(echo "$$req") <(echo "$$all")) ; \
	nreq=$$(echo "$$req" | grep -c .)

# The optional and versions sections (check-optional.awk): what each package's optional
# dependencies came to, the required alternatives picked, every gate beside what it explains.
_gate_optional = { echo "$$optl" ; echo "$$opt" | sed 's/^/GATE /' ; echo "$$req" | sed 's/^/REQ /' ; } \
	| awk -f $(BASEDIR)/mk/spksrc.rules/check-optional.awk -v root='$(call tree)/$(notdir $(CURDIR))' \
	      -v metas='$(_gate_meta_spks)' -v ok='$(_mk_ok)' -v bad='$(_mk_bad)' -v op='$(_mk_opt)' \
	      -v dim='$(C_DIM)' -v cy='$(C_CYAN)' -v rst='$(C_RESET)' -v depth='$(or $(CHECK_DEPTH),0)'

# Each meta spk under its path, then what its check-as-meta shows, one level further in --
# its own metas included, so ffmpeg8's videodriver comes under ffmpeg8. "from metas" labels
# the first at the top level only. Three levels at most, should two metas ever name each other.
# The sub-make runs as a check from the meta's directory would: without what this package
# exports, such as FFMPEG_PACKAGE, which would turn the ffmpeg meta on inside spk/ffmpeg8.
_gate_from_metas = ind=$$(printf '%*s' $$((2 * $(or $(CHECK_DEPTH),0))) '') ; \
	$(if $(filter 0 1 2,$(or $(CHECK_DEPTH),0)),$(foreach n,$(_gate_meta_ns),\
	   printf "      %-11s %s%s%s%s\n" "$(if $(CHECK_DEPTH),,$(if $(filter $(n),$(firstword $(_gate_meta_ns))),from metas))" "$$ind" "$(C_CYAN)" "spk/$($(n)_PACKAGE)" "$(C_RESET)" ; \
	   out=$$(env -u RUN_ID -u DEP_FLAT_STAMP_DIR -u SPK_LIST_STAMP_DIR -u EXCLUDE_DEPENDS -u PRECHECK_TREE_DONE \
	          $(foreach m,$(META_NAMESPACES),-u $(m)_PACKAGE) $(MAKE) --no-print-directory -s -C $(BASEDIR)/spk/$($(n)_PACKAGE) check-as-meta \
	          CHECK_DEPTH=$$(( $(or $(CHECK_DEPTH),0) + 1 )) CHECK_SHOWN="$(strip $(CHECK_SHOWN) $(_gate_meta_spks))" \
	          ARCH=$(ARCH) TCVERSION=$(TCVERSION) \
	          WORK_DIR=$(BASEDIR)/spk/$($(n)_PACKAGE)/work-$(ARCH)-$(TCVERSION) 2>/dev/null) ; \
	   if [ -n "$$out" ] ; then echo "$$out" ; else printf "      %-11s %s  %s%s%s\n" "" "$$ind" "$(C_DIM)" "nothing on this arch" "$(C_RESET)" ; fi ;)) true

# Package in a column of its own, reason after it, the runtime-floor remark shortened and dimmed.
# $(1) the mark before each package; the shell's lbl names the first row.
_gate_fmt = awk -v mark='$(1)' -v lbl="$$lbl" -v dim='$(C_DIM)' -v rst='$(C_RESET)' \
	'{ p = $$1 ; $$1 = "" ; r = substr($$0, 2) ; \
	   gsub(/ \(a runtime floor: no toolchain can lift it\)/, " " dim "(runtime floor)" rst, r) ; \
	   printf "      %-11s %s%-26s %s\n", (NR == 1 ? lbl : ""), mark, p, r }'

# The required section: the package's own gate, then each dependency its Makefile names
# (DEPENDS, without the metas and the optional ones, which have sections of their own), then
# the other gates of the tree. A dependency is ✗ for its own gate, or -- refused builds only,
# one walk each -- for a gate in its tree, which it names, in grey: not a gate of its own.
# $$req holds "<pkg> <reason>" lines; _gate_req_lines tags each B (a gate), I (blocked by a
# gate below) or O, which _gate_req_fmt prints and the verdict counts.
_gate_direct   = $(filter-out $(_gate_excl) $(filter-out $(_ODEP_REQ_CANDS),$(OPTIONAL_DEPENDS)),$(DEPENDS))
_gate_req_lines = self='$(call tree)/$(notdir $(CURDIR))' ; \
	{ echo "$$req" | awk -v s="$$self" '$$1 == s { print "B " $$0 }' ; \
	  for d in $(_gate_direct) ; do \
	    own=$$(echo "$$req" | awk -v d="$$d" '$$1 == d') ; \
	    if [ -n "$$own" ] ; then echo "B $$own" ; continue ; fi ; \
	    sub= ; [ $$nreq -gt 0 ] && sub=$$(env -u RUN_ID -u DEP_FLAT_STAMP_DIR -u SPK_LIST_STAMP_DIR -u EXCLUDE_DEPENDS \
	        DEPENDENCY_WALK=1 $(MAKE) --no-print-directory -s -C $(BASEDIR)/$$d dependency-unsupported \
	        ARCH=$(ARCH) TCVERSION=$(TCVERSION) 2>/dev/null | grep -E '^(cross|driver|spk|diyspk|native|python|kernel)/' \
	        | cut -d' ' -f1 | sort -u | paste -sd' ' | sed 's/ /, /g') ; \
	    if [ -n "$$sub" ] ; then echo "I $$d depends on $$sub" ; else echo "O $$d" ; fi ; \
	  done ; \
	  echo "$$req" | awk -v s="$$self" -v l=" $(_gate_direct) " 'NF && $$1 != s && index(l, " " $$1 " ") == 0 { print "B " $$0 }' ; }
_gate_req_fmt = awk -v ok='$(_mk_ok)' -v bad='$(_mk_bad)' -v ind='$(_mk_opt)' -v dim='$(C_DIM)' -v rst='$(C_RESET)' \
	  '{ t = $$1 ; m = (t == "B" ? bad : (t == "I" ? ind : ok)) ; p = $$2 ; $$1 = $$2 = "" ; r = substr($$0, 3) ; \
	     gsub(/ \(a runtime floor: no toolchain can lift it\)/, " " dim "(runtime floor)" rst, r) ; \
	     if (r == "") printf "      %-11s %s %s\n", (NR == 1 ? "required" : ""), m, p ; \
	     else printf "      %-11s %s %-26s %s%s%s\n", (NR == 1 ? "required" : ""), m, p, (t == "I" ? dim : ""), r, (t == "I" ? rst : "") ; n++ } \
	   END { if (!n) printf "      %-11s %s all met\n", "required", ok }'

# The toolchain the floors were compared against.
_gate_toolchain = gcc $(TC_GCC)$(if $(_OVERLAY_GCC_ON),$(if $(TC_GCC_VENDOR), (overlay; vendor $(TC_GCC_VENDOR)), (overlay))) · glibc $(TC_GLIBC) · kernel $(TC_KERNEL)$(if $(TC_BINUTILS), · binutils $(TC_BINUTILS))$(if $(filter-out stable,$(TC_RUSTC)), · rustc $(TC_RUSTC))

# This package's own optional dependencies its tree refuses, the count check-brief gives:
# depend.mk's verdict 0, but for what a meta spk adds there (META_OPTIONAL_DEPENDS) and the
# versions of a required alternative (_ODEP_REQ_CANDS): glib-latest passed over for
# glib-2.66 is a version choice, not an option lost.
_gate_refused = $(patsubst cross/%,%,$(foreach p,$(sort $(filter-out $(DEPENDS) $(META_OPTIONAL_DEPENDS) $(_ODEP_REQ_CANDS),$(OPTIONAL_DEPENDS))),$(if $(filter 0,$(_ODEP_OK_$(subst /,__,$(p)))),$(p))))

# A mark before each dependency: obtained, blocking, optional not obtained (a grey ✗:
# the section, required or optional, says it apart without colours).
_mk_ok       = $(C_GREEN)✓$(C_RESET)
_mk_bad      = $(C_RED)✗$(C_RESET)
_mk_opt      = $(C_DIM)✗$(C_RESET)
# One dependency per line, its mark before it: $(call _gate_lines,<label>,<mark>,<names>,<note>),
# the label on the first line only, the note after each name.
_gate_lines  = $(foreach p,$(3),printf "      %-11s %s %s%s\n" "$(if $(filter $(p),$(firstword $(3))),$(1))" "$(2)" "$(p)" "$(if $(4),   $(C_DIM)$(4)$(C_RESET))" ;)

# Every capability gate in the dependency tree that this arch fails, or nothing when it
# builds. Pure diagnostic: reads the declared floors across the tree, extracts no toolchain.
# Exits 2 on a refused arch, as its build would; CHECK_INFO=1 (help) only reports.
.PHONY: check
check: SHELL:=/bin/bash
check:  ## Report the capability gates ARCH/TCVERSION fails (see also check-<arch>-<vers>)
	@$(_gate_walks) ; \
	rl=$$($(_gate_req_lines)) ; nblk=$$(echo "$$rl" | grep -c '^[BI] ') ; \
	if [ $$nreq -gt 0 ] ; then \
	   v="$(_mk_bad) $(C_RED)REFUSED$(C_RESET) ($$nreq gate$$([ $$nreq -gt 1 ] && echo s), $$nblk blocked)" ; \
	else \
	   v="$(_mk_ok) $(C_GREEN)OK$(C_RESET)" ; \
	fi ; \
	printf "===>  %s%s%s · %s · check: %s\n" "$(C_BOLD)" "$(NAME)" "$(C_RESET)" "$(ARCH)-$(TCVERSION)" "$$v" ; \
	printf "      %-11s %s\n" "toolchain" "$(_gate_toolchain)" ; \
	echo "$$rl" | $(_gate_req_fmt) ; \
	$(_gate_optional) ; \
	$(_gate_from_metas) ; \
	[ $$nreq -eq 0 ] || [ -n "$(CHECK_INFO)" ] || exit 2

# A meta spk's tree, as another package's check shows it under "from metas": its sections,
# indented CHECK_DEPTH levels, and its own metas.
.PHONY: check-as-meta
check-as-meta: SHELL:=/bin/bash
check-as-meta:
	@$(_gate_walks) ; $(_gate_optional) -v meta=1 ; $(_gate_from_metas)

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
	      "$${left:+ · $(_mk_opt) $(C_DIM)$$(echo $$left | wc -w) optional refused ($$(echo $$left | sed 's/ /, /g'))$(C_RESET)}" \
	      "$(C_DIM)" "$(ARCH)-$(TCVERSION)" "$(C_RESET)" ; \
	fi
