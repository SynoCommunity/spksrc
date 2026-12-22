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

# The meta spks a package builds first: listed under "from metas", each one's tree in detail
# being its own make check, and left out of this package's sections with what they provide
# (<NS>_DEPENDS, cross/ffmpeg8 for the ffmpeg meta), which the build does not make here
# either. Not the package itself: spk/ffmpeg8 includes the ffmpeg meta, which names it.
_gate_meta_all  = $(sort $(foreach n,$(META_NAMESPACES),$(if $(filter $(call tree)/$(notdir $(CURDIR)),spk/$($(n)_PACKAGE)),,$(n))))
_gate_meta_spks = $(foreach n,$(_gate_meta_all),spk/$($(n)_PACKAGE))
_gate_excl      = $(strip $(EXCLUDE_DEPENDS) $(_gate_meta_spks) $(foreach n,$(_gate_meta_all),$($(n)_DEPENDS)))
# What the metas add to OPTIONAL_DEPENDS, their whole-arch supersets: not followed by the
# optional walk. But for the package's own namespace, which is its tree.
_gate_meta_opt  = $(filter-out $(foreach n,$(filter-out $(_gate_meta_all),$(META_NAMESPACES)),$($(n)_DEPENDS)),$(META_OPTIONAL_DEPENDS))
# The dependencies its Makefile names, without the metas and the optional ones.
_gate_direct    = $(filter-out $(_gate_excl) $(filter-out $(_ODEP_REQ_CANDS),$(OPTIONAL_DEPENDS)),$(DEPENDS))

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

# A dependency or meta with no gate of its own, on a refused arch: the gates in its tree,
# one walk each, as SUB <dep> <pkg>... $(1): what else the walk runs without -- for a meta,
# what this package exports, such as FFMPEG_PACKAGE, as a check from its directory would.
_gate_sub = echo "$$req" | grep -q "^$$d " || { \
	sub=$$(env -u RUN_ID -u DEP_FLAT_STAMP_DIR -u SPK_LIST_STAMP_DIR -u EXCLUDE_DEPENDS $(1) \
	    DEPENDENCY_WALK=1 $(MAKE) --no-print-directory -s -C $(BASEDIR)/$$d dependency-unsupported \
	    ARCH=$(ARCH) TCVERSION=$(TCVERSION) WORK_DIR=$(BASEDIR)/$$d/work-$(ARCH)-$(TCVERSION) 2>/dev/null \
	    | grep -E '^(cross|driver|spk|diyspk|native|python|kernel)/' | cut -d' ' -f1 | sort -u | paste -sd' ') ; \
	[ -z "$$sub" ] || echo "SUB $$d $$sub" ; }
_gate_subs = if [ $$nreq -gt 0 ] ; then \
	  for d in $(_gate_direct) ; do $(call _gate_sub) ; done ; \
	  for d in $(_gate_meta_spks) ; do $(call _gate_sub,-u PRECHECK_TREE_DONE $(foreach m,$(META_NAMESPACES),-u $(m)_PACKAGE)) ; done ; \
	fi

_gate_report = python3 $(BASEDIR)/mk/spksrc.rules/check-report.py --target $(ARCH)-$(TCVERSION)

# This package's own optional dependencies its tree refuses, the count check-brief gives:
# depend.mk's verdict 0, but for what a meta spk adds there (META_OPTIONAL_DEPENDS) and the
# versions of a required alternative (_ODEP_REQ_CANDS): glib-latest passed over for
# glib-2.66 is a version choice, not an option lost.
_gate_refused = $(patsubst cross/%,%,$(foreach p,$(sort $(filter-out $(DEPENDS) $(META_OPTIONAL_DEPENDS) $(_ODEP_REQ_CANDS),$(OPTIONAL_DEPENDS))),$(if $(filter 0,$(_ODEP_OK_$(subst /,__,$(p)))),$(p))))

# Every capability gate in the dependency tree that this arch fails, or nothing when it
# builds. Pure diagnostic: reads the declared floors across the tree, extracts no toolchain.
# Exits 2 on a refused arch, as its build would; CHECK_INFO=1 (help) only reports.
.PHONY: check
check: SHELL:=/bin/bash
check:  ## Report the capability gates ARCH/TCVERSION fails (see also check-<arch>-<vers>)
	@$(_gate_walks) ; \
	{ echo "$$optl" ; echo "$$opt" | sed 's/^/GATE /' ; echo "$$req" | sed 's/^/REQ /' ; $(_gate_subs) ; } \
	| CHECK_INFO=$(CHECK_INFO) $(_gate_report) check --name '$(NAME)' --root '$(call tree)/$(notdir $(CURDIR))' \
	    --toolchain '$(_ovl_toolchain)' --direct '$(_gate_direct)' --metas '$(_gate_meta_spks)'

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
	@$(_gate_walk) | sed 's/^/REQ /' | $(_gate_report) brief --refused '$(_gate_refused)'
