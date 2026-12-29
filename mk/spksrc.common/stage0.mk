###############################################################################
# spksrc.common/stage0.mk
#
# Early toolchain bootstrap: resolves TC_GCC (and TC_VERS, TC_KERNEL, ...)
# BEFORE the package's DEPENDS are parsed, so version_ge($(TC_GCC),...) gated
# dependencies (shaderc, vulkan, numpy, ...) evaluate against a real GCC
# version instead of an empty one on a cold tree. Applies to both cross/ and
# spk/ packages.
#
# ┌──────────────────────────────────────────────────────────────────────┐
# │ stage0  (PARSE time, this file) -- two steps, guarded separately     │
# │                                                                      │
# │ 1. IDENTITY, every parse. Witness: the file itself.                  │
# │                                                                      │
# │   <pkg work dir>/tc_vars.mk missing?                                 │
# │        ▼                                                             │
# │   make WORK_DIR=<pkg work dir> -C toolchain/<TC> tcvars-identity     │
# │        └─ writes <pkg work dir>/tc_vars.mk. Needs NO extracted       │
# │           toolchain: every value is a constant of its Makefile       │
# │        ▼                                                             │
# │   -include <pkg work dir>/tc_vars.mk  ->  TC_GCC, TC_VERS, ...       │
# │        ▼                                                             │
# │   DEPENDS parse evaluates version_ge($(TC_GCC),...) correctly        │
# │                                                                      │
# │ 2. TOOLCHAIN, once per arch: the first build for it in a fresh tree, │
# │    then never again. Step 1 does not lead here, the two are          │
# │    independent -- and a goal named on the command line skips this,   │
# │    stage1 doing the real bootstrap in that case.                     │
# │                                                                      │
# │   no explicit goal AND <TC work dir>/<TC_TARGET> missing?            │
# │        ▼                                                             │
# │   make WORK_DIR=<TC work dir> -C toolchain/<TC> toolchain            │
# │        └─ download / extract / patch / rust  (cookie-guarded)        │
# │        └─ on success only: touch <pkg work dir>/.stage0-bootstrap_   │
# │           done, tracing WHICH package paid for the extraction        │
# └──────────────────────────────────────────────────────────────────────┘
#                                  │
#                                  ▼  (recipes run after parse)
# ┌──────────────────────────────────────────────────────────────────────┐
# │ stage1  (RECIPE time, cross-cc.mk / spk.mk) -- ALWAYS runs           │
# │                                                                      │
# │   Guarded by <pkg work dir>/.stage1-tcvars_done, which stage0 never  │
# │   writes: a toolchain already extracted does not skip it, the local  │
# │   tc_vars* still have to be made for THIS package.                   │
# │                                                                      │
# │   make -C toolchain/<TC> toolchain -> no-op when step 2 already ran; │
# │                                       the REAL bootstrap when a goal │
# │                                       on the command line skipped it │
# │   make WORK_DIR=<pkg work dir> \                                     │
# │        -C toolchain/<TC> tcvars    -> the six OTHER tc_vars* files;  │
# │                                       they embed INSTALL_PREFIX,     │
# │                                       recipe ENV stage0 cannot see.  │
# │                                       tc_vars.mk is already correct  │
# │                                       and left as stage0 wrote it.   │
# └──────────────────────────────────────────────────────────────────────┘
#
# WORK_DIR is the ROOT's, not the package's: depend.mk passes it through
# $(ENV), directories.mk keeps what it is handed (ifndef). One tc_vars.mk per
# tree, and the `env -i` at an spk meta source is where the next one starts.
#
# tc_vars.mk and nothing else: the other files embed INSTALL_PREFIX-derived
# paths, and INSTALL_PREFIX is recipe environment $(shell) cannot see at parse.
# Writing them here bakes in /usr/local and breaks every cmake dependant.
#
# Guards: ARCH non-noarch AND TCVERSION both required, or a sub-make carrying
# one alone derives a bogus syno--<vers> path; skipped inside toolchain/ for
# recursion -- do NOT guard on $(TC), spk.mk sets it before common.mk.
#
# Gotchas: never pass MSG= to the sub-make, a blank one turns recipe message
# lines into shell commands. Its stdout goes to `>&2` so $(shell), which reads
# fd 1 only, keeps the build output out of the parse yet on console and in logs.
#
###############################################################################

ifneq ($(strip $(filter-out noarch,$(ARCH))),)
ifneq ($(strip $(TCVERSION)),)
ifneq ($(call tree),toolchain)

# Inside the "not in toolchain dir" guard so a toolchain build keeps its own
# definitions: TC_WORK_DIR is `?=` there and would hold our bogus syno--/work.
TC_WORK_DIR := $(abspath $(BASEDIR)/toolchain/syno-$(ARCH)-$(TCVERSION)/work)

# Goals that build nothing, and skip the three checks below: no toolchain, an overlay version
# the arch does not ship, a work dir made with other overlays. cat_PLIST too, which an spk's
# copy step runs in each dependency with the spk's WORK_DIR: a driver/ has no overlay there,
# its kernel spk has.
_GOALS_SKIP_STAGE0_CHECKS := clean clean% %clean dependency-% check check-% overlay overlay-% help help-% cat_PLIST

# An arch or a version with no toolchain: nothing is built, and no work dir is made.
_TC_MAKEFILE := $(wildcard $(BASEDIR)/toolchain/syno-$(ARCH)-$(TCVERSION)/Makefile)
ifeq ($(_TC_MAKEFILE),)
ifeq ($(filter $(_GOALS_SKIP_STAGE0_CHECKS),$(MAKECMDGOALS)),)
$(error no toolchain for $(ARCH)-$(TCVERSION): toolchain/syno-$(ARCH)-$(TCVERSION) does not exist)
endif
endif

# An overlay version asked for that the arch does not ship: nothing is built in its place.
ifneq ($(_OVERLAY_VERSIONS_MISSING),)
ifeq ($(filter $(_GOALS_SKIP_STAGE0_CHECKS),$(MAKECMDGOALS)),)
$(error $(_OVERLAY_TC) does not ship $(foreach c,$(_OVERLAY_VERSIONS_MISSING),OVERLAY_$(c)_VERSION=$(OVERLAY_$(c)_VERSION) (available: $(patsubst $(_OVERLAY_TC)_%,%,$(notdir $(_OVERLAY_$(c)_ANY))))))
endif
endif

# Unconditional and ahead of pre-check, so a refused arch still leaves one behind. The
# overlay switches go on the command line -- overlay.mk's export does not reach a $(shell).
# MAKEFLAGS cleared: a $(shell) sub-make inherits -n/-p and would print, not write.
_tc_vars_identity = $(if $(_TC_MAKEFILE),$(shell mkdir -p $(WORK_DIR))$(shell MAKEFLAGS= $(MAKE) WORK_DIR=$(WORK_DIR) $(FWRD_ARGS) --no-print-directory -C $(BASEDIR)/toolchain/syno-$(ARCH)-$(TCVERSION) tcvars-identity >/dev/null 2>&1))
# Whether the work dir recorded its overlays before this parse (stage0.mk is read more than
# once). The files are written together; one missing from an older work dir is added.
ifeq ($(origin _TC_VARS_OVERLAY_EXISTED),undefined)
_TC_VARS_OVERLAY_EXISTED := $(wildcard $(WORK_DIR)/tc_vars.overlay.mk)
endif
ifneq ($(words $(wildcard $(addprefix $(WORK_DIR)/tc_vars,.mk .overlay.mk .synology.mk))),3)
  $(_tc_vars_identity)
endif

# Load toolchain-identity variables for the parse (TC_GCC, TC_VERS, ...), and the overlays
-include $(WORK_DIR)/tc_vars.mk
-include $(WORK_DIR)/tc_vars.overlay.mk

# The overlays the work dir records (TC_OVERLAY_<c>_ON) against what this run resolves.
_TC_VARS_OVERLAY_CHANGED := $(strip $(foreach c,BINUTILS GCC RUSTC,$(if $(filter TRUE FALSE,$(TC_OVERLAY_$(c)_ON)),\
                              $(if $(filter $(TC_OVERLAY_$(c)_ON),$(if $(_OVERLAY_$(c)_ON),TRUE,FALSE)),,$(c)))))
# A work dir is made with its overlays: its flags (-B<shim>, the overlay gcc), and the
# optional-dependency verdicts cached beside them, which the rust version a floor sees
# depends on. A run whose switches resolve otherwise stops.
ifneq ($(_TC_VARS_OVERLAY_CHANGED),)
ifeq ($(filter $(_GOALS_SKIP_STAGE0_CHECKS),$(MAKECMDGOALS)),)
$(error $(WORK_DIR)/tc_vars.overlay.mk was generated with $(foreach c,$(_TC_VARS_OVERLAY_CHANGED),the $(c) overlay $(if $(filter TRUE,$(TC_OVERLAY_$(c)_ON)),ON,OFF)) and this run has it $(foreach c,$(_TC_VARS_OVERLAY_CHANGED),$(if $(_OVERLAY_$(c)_ON),ON,OFF)): run make clean first)
endif
endif

# Keyed on the extracted $(TC_TARGET); the cookie traces who paid for it. Locked,
# on the toolchain's digests, there anyway: the parallel walks of depend.mk bootstrap the
# same toolchain at once, the later ones then finding its cookies.
ifeq ($(filter-out dependency-%,$(MAKECMDGOALS)),)
ifeq ($(wildcard $(TC_WORK_DIR)/$(TC_TARGET)),)
  $(info ===> Bootstrapping toolchain for $(ARCH)-$(TCVERSION) (stage0))
  $(shell flock $(BASEDIR)/toolchain/syno-$(ARCH)-$(TCVERSION)/digests $(MAKE) WORK_DIR=$(TC_WORK_DIR) --no-print-directory -C $(BASEDIR)/toolchain/syno-$(ARCH)-$(TCVERSION) toolchain >&2 && touch $(WORK_DIR)/.stage0-bootstrap_done)
endif
endif

endif
endif
endif
