###############################################################################
# spksrc.rules/depend.mk
#
# Resolves the optional dependencies declared with $(call depend,<pkgs>,<switches>[,<else>])
# (spksrc.common/macros.mk): each goes to DEPENDS with its switches where its own tree
# supports ARCH-TCVERSION, and its <else> goes to CONFIGURE_ARGS where it does not.
#
# The verdict is the one `make check` gives: `dependency-unsupported` run in the
# dependency, its required tree included, empty when every gate is met. One sub-make per
# candidate, run in parallel once per WORK_DIR and kept in $(_DEPEND_CACHE) with the
# Makefiles it read. Every later parse into that WORK_DIR includes the file instead, unless
# one of those Makefiles, or a file any verdict reads, is newer: all are then computed again.
# The walks run in $(WORK_DIR)/depends, one directory for all, so that nothing is written
# where nothing is built. Not in WORK_DIR itself, whose optional verdicts a walk would take
# for required. Each has its own stamp directory: inherited from a parent make, a shared one
# would let a walk skip what another visited, and hide its gates.
#
# A dependency walk computes verdicts only for required alternatives (a|b with no switch,
# a virtual package): the tree it walks must hold the one that is picked. Optional ones it
# leaves out of DEPENDS unless a build already wrote the file, so the required walk the
# pre-check and `make check` run is the required tree. A verdict walk can resolve required
# alternatives below it in turn, down a tree without cycles. With no ARCH nothing is
# resolved, and OPTIONAL_DEPENDS alone carries them to dependency-list-spk.
#
# Included before pre-check.mk, so DEPENDS is complete before any rule reads it. Each
# outcome takes the place its call left in DEPENDS and CONFIGURE_ARGS, so the order is the
# order of the Makefile.
###############################################################################

# -----------------------------------------------------------------------------
# Where the walks run, make check's too
# -----------------------------------------------------------------------------
# A walk that has alternatives to resolve in turn is already there, and stays. The toolchain's
# identity is copied ahead of the walks, or each would write it, in parallel.
_DEPEND_WALK_DIR = $(if $(filter depends,$(notdir $(WORK_DIR))),$(WORK_DIR),$(WORK_DIR)/depends)
_DEPEND_WALK_PREP = mkdir -p $(_DEPEND_WALK_DIR) && \
    { [ $(_DEPEND_WALK_DIR) = $(WORK_DIR) ] || cp -p $(addprefix $(WORK_DIR)/tc_vars,.mk .overlay.mk .synology.mk) $(_DEPEND_WALK_DIR) 2>/dev/null || : ; }

ifneq ($(strip $(_DEPEND_LIST)),)
ifneq ($(and $(ARCH),$(TCVERSION)),)

# -----------------------------------------------------------------------------
# Candidates
# -----------------------------------------------------------------------------
# Every package a $(call depend,...) may take, before the verdicts tell which: optional
# ones, and each alternative of a required choice.
_DEPEND_CANDIDATES = $(sort $(foreach n,$(_DEPEND_LIST),$(subst |, ,$(_DEPEND_$(n)_PKGS))))
# Those of the required choices alone: one of each has to be taken.
_DEPEND_CANDIDATES_REQUIRED = $(sort $(foreach n,$(_DEPEND_LIST),$(if $(_DEPEND_$(n)_REQ),$(subst |, ,$(_DEPEND_$(n)_PKGS)))))

# -----------------------------------------------------------------------------
# Cache: a verdict and the Makefiles it was read from, per candidate
# -----------------------------------------------------------------------------
_DEPEND_CACHE = $(WORK_DIR)/depend-$(notdir $(CURDIR)).mk
_depend_var = _DEPEND_OK_$(subst /,__,$(1))
_depend_src = _DEPEND_SRC_$(subst /,__,$(1))

# Every file the verdicts read, the candidates' trees and those of alternatives passed over.
_DEPEND_SOURCES = $(sort $(foreach p,$(_DEPEND_CANDIDATES),$($(call _depend_src,$(p)))))
# What any verdict reads: the framework, local.mk, the arch's toolchain and overlays.
_DEPEND_COMMON = $(patsubst $(BASEDIR)/%,%,$(wildcard $(addprefix $(BASEDIR)/,mk local.mk \
                  toolchain/syno-$(ARCH)-$(TCVERSION)/Makefile overlay/syno-$(ARCH)-$(TCVERSION)_*/Makefile)))

# -----------------------------------------------------------------------------
# Load the cache, or drop it when stale
# -----------------------------------------------------------------------------
-include $(_DEPEND_CACHE)

# Stale: a file newer than the verdicts, one gone (find fails), or a verdict without its files.
# The cache is then deleted, and the verdicts it just loaded are forgotten: all are missing
# below, as on a first build.
ifneq ($(wildcard $(_DEPEND_CACHE)),)
_DEPEND_STALE := $(or $(strip $(foreach p,$(_DEPEND_CANDIDATES),$(if $($(call _depend_var,$(p))),$(if $($(call _depend_src,$(p))),,$(p))))),\
                 $(shell cd $(BASEDIR) && find $(_DEPEND_COMMON) $(_DEPEND_SOURCES) \( -name Makefile -o -name '*.mk' \) \
                           -newer $(_DEPEND_CACHE) -print -quit 2>/dev/null || echo gone))
ifneq ($(strip $(_DEPEND_STALE)),)
$(shell rm -f $(_DEPEND_CACHE))
$(foreach p,$(_DEPEND_CANDIDATES),$(eval undefine $(call _depend_var,$(p)))$(eval undefine $(call _depend_src,$(p))))
endif
endif

# -----------------------------------------------------------------------------
# Compute the missing verdicts, and add them to the cache
# -----------------------------------------------------------------------------
# One walk per candidate, in parallel. A walk computes the required ones only, unless
# REPORT_OPTIONAL (make check) asks what each package's optional dependencies came to.
_DEPEND_WANTED = $(if $(and $(filter 1,$(DEPENDENCY_WALK)),$(if $(filter 1,$(REPORT_OPTIONAL)),,1)),$(_DEPEND_CANDIDATES_REQUIRED),$(_DEPEND_CANDIDATES))
_DEPEND_MISSING = $(strip $(foreach p,$(_DEPEND_WANTED),$(if $(filter undefined,$(origin $(call _depend_var,$(p)))),$(p))))
ifneq ($(_DEPEND_MISSING),)
# "<var> := 1" when the dependency's tree is clear, 0 when anything in it refuses the arch,
# then the files of that tree, both from one walk. Only its UNSUPPORTED and SOURCES lines
# count: a toolchain bootstrap shares the walk's stdout.
#
# DEP_WALK_SHARED: these walks, and those that resolve an alternative below them, go through a
# common dependency once (dependency-tree.mk). Removed by the make that created it.
_DEPEND_NEW := $(shell $(_DEPEND_WALK_PREP) ; \
    export DEP_WALK_SHARED=$(or $(DEP_WALK_SHARED),$(_DEPEND_WALK_DIR)/.shared-$$$$) ; mkdir -p $$DEP_WALK_SHARED ; \
    printf '%s\n' $(_DEPEND_MISSING) | xargs -P $$(nproc) -I{} sh -c ' \
      v=$$(echo {} | sed "s|/|__|g") ; \
      out=$$(env -u RUN_ID -u DEP_FLAT_STAMP_DIR -u SPK_LIST_STAMP_DIR DEPENDENCY_WALK=1 \
                 $(MAKE) -s --no-print-directory -C $(BASEDIR)/{} dependency-flat-raw REPORT_UNSUPPORTED=1 REPORT_OPTIONAL= \
                 ARCH=$(ARCH) TCVERSION=$(TCVERSION) WORK_DIR=$(_DEPEND_WALK_DIR) 2>/dev/null \
             | grep -E "^(UNSUPPORTED|SOURCES) ") ; \
      if echo "$$out" | grep -q "^UNSUPPORTED " ; then echo "_DEPEND_OK_$$v~:=~0" ; else echo "_DEPEND_OK_$$v~:=~1" ; fi ; \
      echo "_DEPEND_SRC_$$v~:=~$$(echo "$$out" | sed -n "s/^SOURCES //p" | tr " " "\n" | sort -u | paste -sd"~")"' | sort $(if $(DEP_WALK_SHARED),,; rm -rf $$DEP_WALK_SHARED))
$(foreach l,$(_DEPEND_NEW),$(eval $(subst ~, ,$(l))))
$(shell printf '%s\n' $(subst ~, ,$(foreach l,$(_DEPEND_NEW),'$(l)')) >> $(_DEPEND_CACHE))
endif

# -----------------------------------------------------------------------------
# Pick what each call takes
# -----------------------------------------------------------------------------
# A group (space-separated) resolves when every member has a supported alternative (|-separated).
_depend_pick = $(firstword $(foreach a,$(subst |, ,$(1)),$(if $(filter 1,$($(call _depend_var,$(a)))),$(a))))
_depend_take = $(strip $(foreach g,$(1),$(call _depend_pick,$(g))))
# Required: the first supported alternative, else the last, which the walk then refuses.
_depend_must = $(strip $(foreach g,$(1),$(or $(call _depend_pick,$(g)),$(lastword $(subst |, ,$(g))))))

# What each call resolves to: _DEPEND_<n>_DEP for DEPENDS, _DEPEND_<n>_ARG for CONFIGURE_ARGS.
$(foreach n,$(_DEPEND_LIST),\
  $(if $(_DEPEND_$(n)_REQ),\
    $(eval _DEPEND_$(n)_DEP := $(call _depend_must,$(_DEPEND_$(n)_PKGS))),\
  $(if $(filter $(words $(_DEPEND_$(n)_PKGS)),$(words $(call _depend_take,$(_DEPEND_$(n)_PKGS)))),\
    $(eval _DEPEND_$(n)_DEP := $(call _depend_take,$(_DEPEND_$(n)_PKGS)))$(eval _DEPEND_$(n)_ARG := $(_DEPEND_$(n)_ON)),\
    $(eval _DEPEND_$(n)_ARG := $(_DEPEND_$(n)_OFF)))))

endif

# -----------------------------------------------------------------------------
# Put it in DEPENDS and CONFIGURE_ARGS
# -----------------------------------------------------------------------------
# Each call left _depend_<n>_ where it stood; put its outcome there, or nothing (no ARCH, or
# an optional dependency a walk does not resolve). Done in every case, so no placeholder
# ever reaches a recipe or a walk. On the unexpanded text, reassigned recursively: a
# $(VAR) in CONFIGURE_ARGS still expands when read, after the includes that define it.
_DEPEND_RAW_DEPENDS        := $(value DEPENDS)
_DEPEND_RAW_CONFIGURE_ARGS := $(value CONFIGURE_ARGS)
$(foreach n,$(_DEPEND_LIST),\
  $(eval _DEPEND_RAW_DEPENDS        := $$(subst _depend_$(n)_,$$(_DEPEND_$(n)_DEP),$$(_DEPEND_RAW_DEPENDS)))\
  $(eval _DEPEND_RAW_CONFIGURE_ARGS := $$(subst _depend_$(n)_,$$(_DEPEND_$(n)_ARG),$$(_DEPEND_RAW_CONFIGURE_ARGS))))
$(eval DEPENDS = $(_DEPEND_RAW_DEPENDS))
$(eval CONFIGURE_ARGS = $(_DEPEND_RAW_CONFIGURE_ARGS))

endif
