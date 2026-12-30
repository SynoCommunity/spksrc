###############################################################################
# spksrc.rules/dependency-tree.mk
#
# Provides targets to inspect, traverse, and list package dependencies.
#
# Main features:
#  - Recursive dependency traversal with caching
#  - Parallel execution using GNU make job server
#  - Deterministic, sorted output
#  - Per-run temporary directories to avoid collisions
#  - Optional dependency subtree exclusion
#  - Optional filtering of output by dependency relation type (DEPENDS_TYPE)
#  - Context-aware traversal: when ARCH and TCVERSION are both set, OPTIONAL_DEPENDS
#    are excluded at every level so only toolchain-resolved DEPENDS are reported.
#  - Reporting why a tree refuses an arch, not just what it contains
#
# Switches, set by the caller on the sub-make command line:
#  REPORT_UNSUPPORTED
#      Each package visited also prints why it refuses this arch, so one walk
#      yields both the tree and every refusal in it. See dependency-unsupported.
#  WALK_OPTIONAL_DEPENDS
#      Walk OPTIONAL_DEPENDS even under an arch context, which normally drops
#      them. For reporting only: what gets built is unchanged.
#
# Root-level Targets (available only when BASEDIR is empty):
#  dependency-list-spk
#      Runs dependency-list for every package under spk/* in parallel and
#      aggregates the results into a sorted output.
#      When ARCH and TCVERSION are provided, each package is evaluated in
#      that toolchain context, yielding a resolved, arch-specific dependency list.
#
# Package-level Targets (available inside cross|spk|diyspk|toolchain directories):
#  dependency-tree
#      Recursively prints a dependency tree. Indentation reflects MAKELEVEL
#      and visualizes dependency depth.  Unaffected by EXCLUDE_DEPENDS and
#      DEPENDS_TYPE.
#
#  dependency-flat
#      Returns a sorted, unique list of dependency paths (one per line),
#      filtered by DEPENDS_TYPE.
#      Default: all types when ARCH/TCVERSION are absent;
#               OPTIONAL_DEPENDS excluded when both ARCH and TCVERSION are set.
#
#  dependency-unsupported
#      Prints every package in the tree that refuses this arch, one per line, as
#      "<tree>/<package> <reason>[, <reason>...]". Empty when the tree accepts it.
#      Read by `make check-<arch>-<tcvers>` and by the pre-check.
#
#  dependency-list
#      Prints a single-line, space-separated list of dependencies for the
#      current package, filtered by DEPENDS_TYPE.
#      Output format:
#          $(NAME): cross/foo cross/bar native/baz ...
#
# Internal Supporting Targets:
#  dependency-flat-raw
#      Traverses all dependency types in parallel and emits annotated lines
#      "TYPE dep/path". Used internally by dependency-flat and dependency-list
#      to filter output by DEPENDS_TYPE without re-traversing the graph.
#      Cleans up the stamp directory on completion.
#
#  dependency-flat-mk
#      Parallel orchestrator — invokes all dep-flat-mk-% targets.
#      Emits nothing itself, except the package's own verdict under
#      REPORT_UNSUPPORTED; the rest comes from dep-flat-mk-% targets.
#
#  dep-flat-mk-%
#      Processes a single dependency during traversal.
#      Target name encodes the relation type and dependency path:
#          dep-flat-mk-DEPENDS__cross__openssl3
#          dep-flat-mk-NATIVE_DEPENDS__native__nasm
#      Emits "TYPE dep/path", then recurses into the dependency traversing
#      all applicable types. Stamp is keyed on dep path only to avoid
#      re-traversing; if already stamped the type annotation is still emitted
#      for this relation.
#      ARCH and TCVERSION are forwarded at every recursion level so that
#      conditional DEPENDS in sub-packages are evaluated in the correct
#      toolchain context.
#
#  dependency-list-spk-%
#      Executes dependency-list for a single spk package. Output is written
#      to a temporary file and later aggregated by dependency-list-spk.
#
# Variables:
#          ALL_DEPENDS: Sorted union of dependency types used for traversal.
#                       When ARCH and TCVERSION are both set, OPTIONAL_DEPENDS
#                       is excluded; otherwise all types are included.
#  DEP_FLAT_TARGETS_MK: Annotated dep-flat-mk-% targets for all dependencies.
#                       Uses deferred expansion (=) so that DEPENDS defined
#                       after the include of this file (e.g. in cross-virtual
#                       packages) are captured correctly at evaluation time.
#               RUN_ID: Unique identifier for the current dependency traversal run.
#   DEP_FLAT_STAMP_DIR: Temporary directory used to cache visited dependencies.
#                       Stamp files are named after the encoded dep path:
#                           /tmp/<RUN_ID>-dep-flat-mk/cross__openssl3
#                           /tmp/<RUN_ID>-dep-flat-mk/native__nasm
#                       Each stamp is an empty file — its presence means the
#                       dependency was already visited and recursed into.
#   SPK_LIST_STAMP_DIR: Temporary directory for per-package dependency-list output
#                       files during dependency-list-spk execution.
#      EXCLUDE_DEPENDS: Optional space-separated list of dependencies to ignore
#                       during traversal (e.g. "cross/ffmpeg7"). Excluded
#                       dependencies and their entire subtrees are skipped.
#         DEPENDS_TYPE: Filter output by dependency relation type.
#                       Values: DEPENDS BUILD_DEPENDS OPTIONAL_DEPENDS NATIVE_DEPENDS
#                       Can be combined: "DEPENDS OPTIONAL_DEPENDS"
#                       Default: all types when ARCH/TCVERSION absent;
#                                DEPENDS BUILD_DEPENDS NATIVE_DEPENDS when both set.
#                       Traversal always visits applicable types regardless of
#                       this setting.
#
# Notes:
#  - Target availability depends on call context:
#        * Root level (BASEDIR empty): dependency-list-spk
#        * Package directories: dependency-tree, dependency-flat, dependency-list
#  - When ARCH and TCVERSION are both provided, OPTIONAL_DEPENDS are suppressed
#    at every level of the traversal. Each package's conditional DEPENDS (e.g.
#    based on TC_GCC or TC_KERNEL) are resolved in that toolchain context,
#    producing an arch- and DSM-version-specific dependency list.
#  - When ARCH and TCVERSION are absent, OPTIONAL_DEPENDS are included to
#    ensure all possible dependencies across all toolchains are discovered.
#    Packages with conditional dependencies must define OPTIONAL_DEPENDS as a
#    superset of all possible DEPENDS variants for this to work correctly.
#  - Packages using spksrc.cross-virtual.mk that require toolchain macros
#    (version_ge, TC_GCC, TC_KERNEL, etc.) before their conditional DEPENDS
#    must include spksrc.common.mk early, then define their DEPENDS, and
#    include spksrc.cross-virtual.mk last. Example:
#        OPTIONAL_DEPENDS = cross/foo-latest cross/foo-1.0
#        include ../../mk/spksrc.common.mk
#        ifeq ($(call version_ge, $(TC_GCC), 7.5),1)
#        DEPENDS = cross/foo-latest
#        else
#        DEPENDS = cross/foo-1.0
#        endif
#        include ../../mk/spksrc.cross-virtual.mk
#  - ALL_DEPENDS and DEP_FLAT_TARGETS_MK use deferred expansion (=) rather
#    than immediate expansion (:=) so that DEPENDS assigned after the include
#    of this file are visible when these variables are first used.
#  - ARCH and TCVERSION are explicitly forwarded to every recursive make call
#    so that sub-package Makefiles evaluate their conditional DEPENDS correctly.
#  - Recursive make calls must not abort when DEPENDENCY_WALK=1 is set
#    (errors are redirected to /dev/null).
#  - Temporary directories are unique per run and removed automatically.
#  - Output interleaving is avoided to ensure safe parallel execution.
###############################################################################

# Allows early access to stage0 environment
include $(BASEDIR)/mk/spksrc.common.mk

# DEPENDS_TYPE filters output by dependency relation type.
# Values: DEPENDS BUILD_DEPENDS OPTIONAL_DEPENDS NATIVE_DEPENDS
# Can be combined: "DEPENDS OPTIONAL_DEPENDS"
# Default: all types when ARCH and TCVERSION are absent.
#          When both ARCH and TCVERSION are set, OPTIONAL_DEPENDS is excluded
#          so that only toolchain-resolved DEPENDS are reported.
_DEFAULT_DEPENDS_TYPE := DEPENDS BUILD_DEPENDS NATIVE_DEPENDS
ifeq (,$(and $(ARCH),$(TCVERSION)))
  _DEFAULT_DEPENDS_TYPE += OPTIONAL_DEPENDS
endif
DEPENDS_TYPE ?= $(_DEFAULT_DEPENDS_TYPE)

# -------------------------------------------------------------------
# ALL_DEPENDS: union of dependency types used for traversal.
#   When ARCH and TCVERSION are both set, OPTIONAL_DEPENDS is excluded
#   so traversal follows only the resolved dependency graph for that
#   toolchain context.  When absent, all types are included to discover
#   every possible dependency across all toolchains.
#
# DEP_FLAT_TARGETS_MK: annotated dep-flat-mk-% targets encoding relation
#   type and dependency path:
#       dep-flat-mk-DEPENDS__cross__openssl3
#       dep-flat-mk-NATIVE_DEPENDS__native__nasm
#   dep-flat-mk-% extracts the type and path from the target name and emits
#   "TYPE dep/path" so dependency-flat and dependency-list can filter by
#   DEPENDS_TYPE without re-traversing the graph.
#
# Both variables use deferred expansion (=) rather than immediate (:=) so
# that DEPENDS defined after the include of this file — as is required for
# packages using spksrc.cross-virtual.mk — are visible when these variables
# are first evaluated (i.e. when dependency-flat-mk resolves its prerequisites).
# -------------------------------------------------------------------
ALL_DEPENDS         = $(sort $(NATIVE_DEPENDS) $(BUILD_DEPENDS) $(DEPENDS) $(if $(and $(ARCH),$(TCVERSION)),,$(OPTIONAL_DEPENDS)))

# An arch context drops OPTIONAL_DEPENDS, not being built; WALK_OPTIONAL_DEPENDS walks them
# anyway, to REPORT what an optional branch would demand. Nothing about the build changes.
_walk_optional = $(if $(WALK_OPTIONAL_DEPENDS),$(OPTIONAL_DEPENDS),$(if $(and $(ARCH),$(TCVERSION)),,$(OPTIONAL_DEPENDS)))

DEP_FLAT_TARGETS_MK = $(strip \
  $(addprefix dep-flat-mk-DEPENDS__,          $(subst /,__,$(DEPENDS))) \
  $(addprefix dep-flat-mk-BUILD_DEPENDS__,    $(subst /,__,$(BUILD_DEPENDS))) \
  $(addprefix dep-flat-mk-OPTIONAL_DEPENDS__, $(subst /,__,$(_walk_optional))) \
  $(addprefix dep-flat-mk-NATIVE_DEPENDS__,   $(subst /,__,$(NATIVE_DEPENDS))))

# -------------------------------------------------------------------
# Root-level detection and spk package discovery
#
# AT_ROOT_LEVEL is set when BASEDIR resolves to the current directory,
# meaning make was invoked from the spksrc root. Comparison uses
# absolute paths to be independent of directory name.
#
# At root level, only dependency-list-spk is available.
# -------------------------------------------------------------------
AT_ROOT_LEVEL := $(if $(filter $(abspath $(BASEDIR)),$(CURDIR)),1,)

SPK_DIRS     := $(sort $(dir $(wildcard spk/*/Makefile)))
SPK_BROKEN   := $(notdir $(patsubst %/BROKEN,%,$(wildcard spk/*/BROKEN)))
SPK_DISABLED := $(notdir $(patsubst %/DISABLED,%,$(wildcard spk/*/DISABLED)))
SPK_NAMES    := $(filter-out $(SPK_BROKEN) $(SPK_DISABLED),$(notdir $(patsubst %/,%,$(SPK_DIRS))))
SPK_TARGETS  := $(addprefix dependency-list-spk-,$(SPK_NAMES))

# -------------------------------------------------------------------
# Per-run temporary directories
# -------------------------------------------------------------------
ifndef RUN_ID
RUN_ID              := $(shell mktemp -u spksrc-dependency-tree-XXXXXXXX)
DEP_FLAT_STAMP_DIR  := /tmp/$(RUN_ID)-dep-flat-mk
SPK_LIST_STAMP_DIR  := /tmp/$(RUN_ID)-spk-list

export RUN_ID
export DEP_FLAT_STAMP_DIR
export SPK_LIST_STAMP_DIR
endif

# Ensure dependency traversal stamp directory exists
$(DEP_FLAT_STAMP_DIR):
	@mkdir -p $@

# Ensure per-spk output directory exists
$(SPK_LIST_STAMP_DIR):
	@mkdir -p $@

# -------------------------------------------------------------------
# Root-level only targets
# -------------------------------------------------------------------
ifeq ($(AT_ROOT_LEVEL),1)

##@ Inspect

# At root level, only dependency-list-spk is available.
# ARCH and TCVERSION are forwarded when provided so each package is
# evaluated in the correct toolchain context.
.PHONY: dependency-list-spk
dependency-list-spk: | $(SPK_LIST_STAMP_DIR)  ## Resolved deps for buildable spk; skips BROKEN/DISABLED, honors DEPENDS_TYPE, EXCLUDE_DEPENDS, ARCH, TCVERSION
	@tmp="$(SPK_LIST_STAMP_DIR)"; \
	trap 'rm -rf "$$tmp"' EXIT HUP INT TERM; \
	failed=0; \
	if [ -n "$(strip $(SPK_TARGETS))" ]; then \
		$(MAKE) -k -j $(nproc) --silent --no-print-directory \
			$(if $(ARCH),ARCH=$(ARCH)) \
			$(if $(TCVERSION),TCVERSION=$(TCVERSION)) \
			$(SPK_TARGETS) || failed=1; \
	fi; \
	if [ $$failed -eq 0 ] && ls "$$tmp"/*.out >/dev/null 2>&1; then cat "$$tmp"/*.out | sort; fi; \
	exit $$failed

# -------------------------------------------------------------------
# dependency-list-spk-%
# Runs dependency-list for a single spk package and writes output to a file.
# ARCH and TCVERSION are forwarded so the package Makefile resolves its
# conditional DEPENDS in the correct toolchain context.
# -------------------------------------------------------------------
.PHONY: dependency-list-spk-%
dependency-list-spk-%: | $(SPK_LIST_STAMP_DIR)
	@DEP_FLAT_RUN_ID=spk-$* \
	DEP_FLAT_STAMP_DIR=/tmp/spksrc-dep-$* \
	$(MAKE) -s --no-print-directory -C spk/$* \
		$(if $(ARCH),ARCH=$(ARCH)) \
		$(if $(TCVERSION),TCVERSION=$(TCVERSION)) \
		dependency-list \
		> $(SPK_LIST_STAMP_DIR)/$*.out

else
# -------------------------------------------------------------------
# Package-level targets (only available inside package directories)
# -------------------------------------------------------------------

# -------------------------------------------------------------------
# dependency-tree
# Recursively prints a dependency tree with indentation based on MAKELEVEL.
# ARCH and TCVERSION are forwarded at each level so conditional DEPENDS
# in sub-packages are evaluated in the correct toolchain context.
# -------------------------------------------------------------------
.PHONY: dependency-tree
dependency-tree:
	@echo $$(perl -e 'print "\\\t" x $(MAKELEVEL),"\n"')+ $(NAME) $(PKG_VERS)
	@for depend in $$(echo "$(ALL_DEPENDS)" | tr ' ' '\n' | sort -u | tr '\n' ' ') ; \
	do \
	  DEPENDENCY_WALK=1 $(MAKE) $(FWRD_ARGS) -s -C ../../$$depend \
	      $(if $(ARCH),ARCH=$(ARCH)) \
	      $(if $(TCVERSION),TCVERSION=$(TCVERSION)) \
	      dependency-tree ; \
	done

# -------------------------------------------------------------------
# dependency-flat-raw
# Internal target. Traverses all applicable dependency types in parallel
# and emits annotated lines "TYPE dep/path" via dep-flat-mk-% targets.
# Used by dependency-flat and dependency-list to filter by DEPENDS_TYPE
# without re-traversing the dependency graph.
# ARCH and TCVERSION are forwarded to dependency-flat-mk so that the
# correct set of dependencies is traversed for the given toolchain context,
# and REPORT_UNSUPPORTED with them, so a caller asking for verdicts gets the
# "UNSUPPORTED <pkg> <reason>" lines interleaved with the "TYPE dep/path" ones.
# Under it too, a walk that stops says why, make's own errors as "FAILED <error>".
# Cleans up the stamp directory on completion.
# -------------------------------------------------------------------
.PHONY: dependency-flat-raw
dependency-flat-raw:
	@PARALLEL_MAKE=max $(MAKE) -j $(nproc) --silent --no-print-directory \
		$(if $(ARCH),ARCH=$(ARCH)) \
		$(if $(TCVERSION),TCVERSION=$(TCVERSION)) \
		$(if $(REPORT_UNSUPPORTED),REPORT_UNSUPPORTED=1) \
		dependency-flat-mk 2>$(if $(REPORT_UNSUPPORTED),$(DEP_FLAT_STAMP_DIR).err || sed -n '/\*\*\*/s/^/FAILED /p' $(DEP_FLAT_STAMP_DIR).err,/dev/null || true)
	@rm -rf $(DEP_FLAT_STAMP_DIR) $(DEP_FLAT_STAMP_DIR).err

# -------------------------------------------------------------------
# dependency-flat
# Returns a sorted, unique list of dependency paths (one per line),
# filtered by DEPENDS_TYPE.
# Default: all types when ARCH/TCVERSION are absent;
#          OPTIONAL_DEPENDS excluded when both ARCH and TCVERSION are set.
# -------------------------------------------------------------------
.PHONY: dependency-flat
dependency-flat:
	@$(MAKE) -s \
		$(if $(ARCH),ARCH=$(ARCH)) \
		$(if $(TCVERSION),TCVERSION=$(TCVERSION)) \
		dependency-flat-raw \
		| awk -v types=" $(DEPENDS_TYPE) " ' \
		  /^(DEPENDS|BUILD_DEPENDS|OPTIONAL_DEPENDS|NATIVE_DEPENDS) / { \
		    if (index(types, " " $$1 " ") > 0) print $$2 \
		  }' \
		| grep -P "^(cross|driver|python|native|spk|diyspk)/" \
		| sort -u

# -------------------------------------------------------------------
# Why this package refuses this arch, in the shape pre-check.mk reports it. Its parts:
#
#   _why_disabled         a BROKEN or DISABLED file in its directory
#   _why_kernel           kernel modules to build, and no kernel source for the arch
#   _why_reason           the optional UNSUPPORTED_ARCHS_REASON, parenthesised
#   _why_arch_list        refused by an arch list, the two lists named apart
#   _why_dsm_window       refused by the DSM/SRM window
#   _why_unsupported      all of the above plus the capability floors, comma-joined
#
# Only _why_unsupported is read outside this block, by dependency-flat-mk below. The version
# comparisons are macros.mk's, the same ones pre-check.mk makes, so what is reported here and
# what is refused there cannot drift apart.
# -------------------------------------------------------------------
_why_reason          = $(if $(strip $(UNSUPPORTED_ARCHS_REASON)), ($(strip $(UNSUPPORTED_ARCHS_REASON))))

_why_arch_list       = $(call comma_append,\
                     $(if $(filter $(ARCH),$(UNSUPPORTED_ARCHS)),unsupported arch$(_why_reason)),\
                     $(if $(filter $(ARCH)-$(TCVERSION),$(UNSUPPORTED_ARCHS_TCVERSION)),unsupported arch-tcversion$(_why_reason)))

_why_dsm_window      = $(strip \
  $(if $(and $(REQUIRED_MIN_DSM),$(call version_ge,$(TCVERSION),3.0),$(call version_lt,$(TCVERSION),$(REQUIRED_MIN_DSM))),DSM $(TCVERSION) < $(REQUIRED_MIN_DSM)) \
  $(if $(and $(REQUIRED_MAX_DSM),$(call version_ge,$(TCVERSION),3.0),$(call version_gt,$(TCVERSION),$(REQUIRED_MAX_DSM))),DSM $(TCVERSION) > $(REQUIRED_MAX_DSM)) \
  $(if $(and $(REQUIRED_MIN_SRM),$(call version_lt,$(TCVERSION),3.0),$(call version_lt,$(TCVERSION),$(REQUIRED_MIN_SRM))),SRM $(TCVERSION) < $(REQUIRED_MIN_SRM)))

_why_disabled        = $(if $(wildcard BROKEN),broken package,$(if $(wildcard DISABLED),disabled package))

_why_kernel          = $(if $(and $(REQUIRE_KERNEL),$(REQUIRE_KERNEL_MODULE),$(TCVERSION)),\
                     $(if $(filter $(ARCH),$(GENERIC_ARCHS))$(filter $(ARCH)-$(TCVERSION),$(AVAILABLE_KERNEL)),,no kernel source for $(ARCH)-$(TCVERSION)))

_why_package         = $(call comma_append,$(_why_disabled),$(strip $(_why_kernel)))
_why_unsupported     = $(call comma_append,$(call comma_append,$(call comma_append,$(_why_package),$(TC_CAPABILITY_UNSUPPORTED)),$(_why_arch_list)),$(_why_dsm_window))

# -------------------------------------------------------------------
# dependency-flat-mk
# Parallel orchestrator — invokes all annotated dep-flat-mk-% targets.
# Emits nothing itself, save one line under REPORT_UNSUPPORTED: this package's own
# verdict, so a single walk yields both the tree and every refusal in it. Emitted by
# the package rather than by its parent, _why_unsupported being correct only in its
# own make, and named <tree>/<pkg> because $(NAME) is the PKG_NAME that cross/foo
# and spk/foo share. With it, SOURCES: the files outside mk/ this package was read from, and
# those its own alternatives were decided from, which depend.mk keeps beside a verdict.
# -------------------------------------------------------------------
_walk_sources = $(sort $(foreach f,$(patsubst $(BASEDIR)/%,%,$(filter $(BASEDIR)/%,$(abspath $(MAKEFILE_LIST)))),\
                  $(if $(or $(filter mk/% local.mk,$(f)),$(findstring /work,$(f))),,$(f))) $(_DEPEND_SOURCES))
.PHONY: dependency-flat-mk
dependency-flat-mk: $(DEP_FLAT_TARGETS_MK)
	@$(if $(and $(strip $(REPORT_UNSUPPORTED)),$(strip $(_why_unsupported))),echo "UNSUPPORTED $(call tree)/$(notdir $(CURDIR)) $(_why_unsupported)",true)
	@$(if $(strip $(REPORT_UNSUPPORTED)),echo "SOURCES $(_walk_sources)",true)
	@$(if $(filter 1,$(REPORT_OPTIONAL)),$(_why_optional)) true

# The metas this package uses, for make check: only their files (spk-meta/) set META_DEPENDS.
# Then what they add to OPTIONAL_DEPENDS, which comes from them, not left out by the package.
_meta_namespaces = $(foreach n,PYTHON FFMPEG VIDEODRV,$(if $(filter $(META_DEPENDS),$($(n)_DEPENDS)),$(n)))
_meta_optional = $(foreach n,$(_meta_namespaces),$(or $($(n)_OPTIONAL_DEPENDS),$($(n)_DEPENDS)))

# Under REPORT_OPTIONAL (make check), what each of this package's own OPTIONAL_DEPENDS came
# to: "OPTIONAL <tree>/<pkg> <dep> used|refused|unpicked|absent opt|req [taken]", from depend.mk's
# verdict -- in DEPENDS, its tree refuses the arch, another alternative taken, or no verdict
# (not declared for this arch, which make check shows only when a gate explains it) -- and
# whether it is an optional dependency or a required alternative (a|b with no switch, a
# virtual package). What a meta adds (_meta_optional) is not reported.
_opt_state   = $(if $(filter $(1),$(DEPENDS)),used,$(if $(filter 0,$(_DEPEND_OK_$(subst /,__,$(1)))),refused,$(if $(filter 1,$(_DEPEND_OK_$(subst /,__,$(1)))),unpicked,absent)))
# The alternative taken over an unpicked one: in the same $(call depend,a|b) call, in DEPENDS.
_opt_taken   = $(firstword $(foreach n,$(_DEPEND_LIST),$(if $(filter $(1),$(subst |, ,$(_DEPEND_$(n)_PKGS))),$(filter-out $(1),$(_DEPEND_$(n)_DEP)))))
_why_optional = $(foreach p,$(sort $(filter-out $(_meta_optional),$(OPTIONAL_DEPENDS))),$(if $(call _opt_state,$(p)),echo "OPTIONAL $(call tree)/$(notdir $(CURDIR)) $(p) $(call _opt_state,$(p)) $(if $(filter $(p),$(_DEPEND_CANDIDATES_REQUIRED)),req,opt) $(call _opt_taken,$(p))" ;))

# -------------------------------------------------------------------
# dep-flat-mk-%
# Processes a single dependency during traversal.
#
#  - Extracts dep_type (DEPENDS, BUILD_DEPENDS, etc.) from target name.
#  - Extracts dep path by stripping the type prefix and decoding __ -> /.
#  - Skips the dependency if it appears in EXCLUDE_DEPENDS.
#  - Emits "TYPE dep/path" for filtering by dependency-flat/dependency-list.
#  - Uses a stamp keyed on dep path to avoid re-traversing (dep_seen, macros.mk);
#    if already stamped, the type annotation is still emitted for this relation.
#    Stamp structure (empty directory, presence = visited):
#        $(DEP_FLAT_STAMP_DIR)/cross__openssl3
#        $(DEP_FLAT_STAMP_DIR)/native__nasm
#  - Recursively invokes dependency-flat-mk in the dependency directory.
#    ARCH and TCVERSION are forwarded so each sub-package evaluates its own
#    conditional DEPENDS in the correct toolchain context, and excludes its
#    own OPTIONAL_DEPENDS when the context is set. WORK_DIR goes with them,
#    as depend.mk sends it through $(ENV) for a real build: the walk then
#    reads the root's tc_vars.mk instead of writing one per package visited.
# -------------------------------------------------------------------
.PHONY: dep-flat-mk-%
dep-flat-mk-%: | $(DEP_FLAT_STAMP_DIR)
	@raw=$*; \
	dep_type=$$(echo "$$raw" | grep -Po '^(DEPENDS|BUILD_DEPENDS|OPTIONAL_DEPENDS|NATIVE_DEPENDS)'); \
	dep=$$(echo "$$raw" | sed "s/^$${dep_type}__//" | sed 's/__/\//g'); \
	case " $(EXCLUDE_DEPENDS) " in \
	   *" $$dep "*) exit 0 ;; \
	esac; \
	echo "$${dep_type} $${dep}"; \
	$(call dep_seen,$(DEP_FLAT_STAMP_DIR),$$dep) && exit 0; \
	DEPENDENCY_WALK=1 \
	$(MAKE) -s --output-sync=target \
		-C ../../$$dep \
		WORK_DIR=$(WORK_DIR) \
		$(if $(REPORT_UNSUPPORTED),REPORT_UNSUPPORTED=1) \
		$(if $(WALK_OPTIONAL_DEPENDS),WALK_OPTIONAL_DEPENDS=1) \
		$(if $(ARCH),ARCH=$(ARCH)) \
		$(if $(TCVERSION),TCVERSION=$(TCVERSION)) \
		dependency-flat-mk

# -------------------------------------------------------------------
# dependency-unsupported
# Every package in the tree that refuses this arch, one per line:
#     <tree>/<package> <reason>[, <reason>...]
# Empty output means the whole tree accepts it. The same stamped walk as dependency-flat, so
# a diamond is visited once and OPTIONAL_DEPENDS stay out unless WALK_OPTIONAL_DEPENDS asks
# for them. The sed keeps the verdicts, and the FAILED lines of a walk that stopped: stage0's
# bootstrap notice shares this stdout.
# -------------------------------------------------------------------
.PHONY: dependency-unsupported
dependency-unsupported:
	@REPORT_UNSUPPORTED=1 $(MAKE) -s \
		$(if $(ARCH),ARCH=$(ARCH)) \
		$(if $(TCVERSION),TCVERSION=$(TCVERSION)) \
		dependency-flat-raw \
		| sed -n -e 's/^UNSUPPORTED //p' -e '/^FAILED /p' \
		| sort -u

# -------------------------------------------------------------------
# dependency-list
# Prints a single-line, space-separated list of dependencies filtered
# by DEPENDS_TYPE. Delegates to dependency-flat for traversal and filtering.
# ARCH and TCVERSION are forwarded so the correct dependency graph is used.
# Output format:
#     <folder>: cross/foo cross/bar native/baz ...
# The key is the directory name, not $(NAME): CI keys its build matrix on
# folders (see SPK_FOLDER in spksrc.rules/pre-check.mk), and a handful of
# packages set SPK_NAME to something else -- spk/ffmpeg4 is SPK_NAME=ffmpeg.
# -------------------------------------------------------------------
.PHONY: dependency-list
dependency-list:
	@echo -n "$(notdir $(CURDIR)): "
	@$(MAKE) -s \
	    $(if $(ARCH),ARCH=$(ARCH)) \
	    $(if $(TCVERSION),TCVERSION=$(TCVERSION)) \
	    dependency-flat | tr '\n' ' '
	@echo ""

# End of package-level targets
endif
