###############################################################################
# spksrc.common/stage0.mk
#
# What the toolchain is (TC_GCC, TC_VERS, TC_KERNEL, ...), known before the package's
# DEPENDS are read: a condition such as version_ge($(TC_GCC),8) needs the real gcc version,
# on a cold tree too. For every package built for an arch, cross/ and spk/ alike.
#
# ┌──────────────────────────────────────────────────────────────────────┐
# │ stage0  (PARSE time, this file) -- at every parse                    │
# │                                                                      │
# │ 1. REFUSE what cannot be built: an arch with no toolchain, an        │
# │    overlay version the arch does not ship.                           │
# │                                                                      │
# │ 2. IDENTITY. One of the three files missing from the work dir?       │
# │      make WORK_DIR=<pkg work dir> -C toolchain/<TC> tcvars-identity  │
# │        └─ tc_vars.mk           what the build takes: TC_GCC, ...     │
# │        └─ tc_vars.overlay.mk   the overlays, and whether each is on  │
# │        └─ tc_vars.synology.mk  what Synology ships, for reference    │
# │      Constants of the toolchain's Makefile: nothing is downloaded.   │
# │      Then the first two are included.                                │
# │                                                                      │
# │ 3. REFUSE a work dir made with other overlays than this run's.       │
# │                                                                      │
# │ 4. TOOLCHAIN, when it was never extracted, for a make with no goal   │
# │    or a dependency walk. Any other goal leaves it to stage1.         │
# │      make WORK_DIR=<TC work dir> -C toolchain/<TC> toolchain         │
# │        └─ download / extract / patch / rust  (cookie-guarded)        │
# │        └─ then <pkg work dir>/.stage0-bootstrap_done, which says     │
# │           which package paid for it                                  │
# └──────────────────────────────────────────────────────────────────────┘
#                                  │
#                                  ▼  (recipes run after parse)
# ┌──────────────────────────────────────────────────────────────────────┐
# │ stage1  (RECIPE time, cross-cc.mk / spk.mk) -- once per work dir     │
# │                                                                      │
# │   Guarded by <pkg work dir>/.stage1-tcvars_done, which stage0 never  │
# │   writes: with a toolchain already there, this work dir still needs  │
# │   its own files.                                                     │
# │                                                                      │
# │   make -C toolchain/<TC> toolchain  -> nothing to do after step 4,   │
# │                                        else the real bootstrap       │
# │   make WORK_DIR=<pkg work dir> \                                     │
# │        -C toolchain/<TC> tcvars     -> the six other tc_vars files:  │
# │                                        flags, autotools, rust, cmake │
# │                                        and the two of meson          │
# └──────────────────────────────────────────────────────────────────────┘
#
# Why only three files here: the six others hold paths made from INSTALL_PREFIX, which is
# recipe environment, out of a $(shell)'s sight at parse. Written here they would have
# /usr/local, and break every cmake dependant.
#
# WORK_DIR is the ROOT's, not the package's: depend.mk passes it through $(ENV), and
# directories.mk keeps what it is handed (ifndef). So one set of files per tree, and the
# `env -i` at an spk meta source is where the next one starts.
#
# When it applies: ARCH (not noarch) and TCVERSION both set, as one alone gives a bogus
# syno--<vers> path; and not inside toolchain/, which would recurse. Do NOT test $(TC) for
# that: spk.mk sets it before common.mk.
#
# Never pass MSG= to the sub-make: a blank one turns recipe message lines into shell
# commands.
###############################################################################

# Goals that report on an arch, refused or not: no check stops them, here, in
# rules/pre-check.mk or in kernel/dependency.mk.
_GOALS_REPORT := check check-% overlay overlay-% help help-%

ifneq ($(strip $(filter-out noarch,$(ARCH))),)
ifneq ($(strip $(TCVERSION)),)
ifneq ($(call tree),toolchain)

# Not set for toolchain/, which has its own, with ?=.
TC_WORK_DIR := $(abspath $(BASEDIR)/toolchain/syno-$(ARCH)-$(TCVERSION)/work)

# -----------------------------------------------------------------------------
# 1. Refuse what cannot be built
# -----------------------------------------------------------------------------
# Goals that build nothing, and skip the checks of steps 1 and 3: no toolchain, an overlay
# version the arch does not ship, a work dir made with other overlays. cat_PLIST too, which an
# spk's copy step runs in each dependency with the spk's WORK_DIR: a driver/ has no overlay
# there, its kernel spk has.
_GOALS_SKIP_STAGE0_CHECKS := $(_GOALS_REPORT) clean clean% %clean dependency-% cat_PLIST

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

# -----------------------------------------------------------------------------
# 2. Identity: write the three files when one is missing, and load them
# -----------------------------------------------------------------------------
# The command, run below. MAKEFLAGS is cleared, or a make -n would print the files instead of
# writing them. FWRD_ARGS has the overlay switches: overlay.mk's export does not reach a
# $(shell).
_tc_vars_identity = $(if $(_TC_MAKEFILE),$(shell mkdir -p $(WORK_DIR))$(shell MAKEFLAGS= $(MAKE) WORK_DIR=$(WORK_DIR) $(FWRD_ARGS) --no-print-directory -C $(BASEDIR)/toolchain/syno-$(ARCH)-$(TCVERSION) tcvars-identity >/dev/null 2>&1))

# Whether the work dir had its overlays recorded before this run, for make overlay. Kept from
# the first read: stage0.mk is read more than once, and writes the file just below.
ifeq ($(origin _TC_VARS_OVERLAY_EXISTED),undefined)
_TC_VARS_OVERLAY_EXISTED := $(wildcard $(WORK_DIR)/tc_vars.overlay.mk)
endif

# Fewer than three: a new work dir, or one made before a file was added. Only what is missing
# is written. Ahead of pre-check.mk, so a refused arch has them too.
ifneq ($(words $(wildcard $(addprefix $(WORK_DIR)/tc_vars,.mk .overlay.mk .synology.mk))),3)
  $(_tc_vars_identity)
endif

# tc_vars.synology.mk is for reference: nothing includes it.
-include $(WORK_DIR)/tc_vars.mk
-include $(WORK_DIR)/tc_vars.overlay.mk

# -----------------------------------------------------------------------------
# 3. Refuse a work dir made with other overlays
# -----------------------------------------------------------------------------
# The overlays whose state in the work dir (TC_<c>_OVERLAY_ON) is not what this run asks. A
# work dir from before a variable was renamed has none, and is refused too.
_TC_VARS_OVERLAY_CHANGED := $(strip $(foreach c,BINUTILS GCC RUSTC,$(if $(wildcard $(WORK_DIR)/tc_vars.overlay.mk),\
                              $(if $(filter $(TC_$(c)_OVERLAY_ON),$(if $(_OVERLAY_$(c)_ON),TRUE,FALSE)),,$(c)))))

# Its flags (-B<shim>, the overlay gcc) and the verdicts depend.mk keeps there hold for the
# overlays it was made with, and those only.
ifneq ($(_TC_VARS_OVERLAY_CHANGED),)
ifeq ($(filter $(_GOALS_SKIP_STAGE0_CHECKS),$(MAKECMDGOALS)),)
$(error $(WORK_DIR)/tc_vars.overlay.mk was generated with $(foreach c,$(_TC_VARS_OVERLAY_CHANGED),the $(c) overlay $(if $(filter TRUE,$(TC_$(c)_OVERLAY_ON)),ON,OFF)) and this run has it $(foreach c,$(_TC_VARS_OVERLAY_CHANGED),$(if $(_OVERLAY_$(c)_ON),ON,OFF)): run make clean first)
endif
endif

# -----------------------------------------------------------------------------
# 4. Toolchain: extract it when it never was
# -----------------------------------------------------------------------------
# Told by the extracted $(TC_TARGET) directory. The lock is on the toolchain's digests file:
# depend.mk's walks run in parallel and get here together, the first one does the work. The
# output goes to stderr, as $(shell) would take stdout into the parse.
ifeq ($(filter-out dependency-%,$(MAKECMDGOALS)),)
ifeq ($(wildcard $(TC_WORK_DIR)/$(TC_TARGET)),)
  $(info ===> Bootstrapping toolchain for $(ARCH)-$(TCVERSION) (stage0))
  $(shell flock $(BASEDIR)/toolchain/syno-$(ARCH)-$(TCVERSION)/digests $(MAKE) WORK_DIR=$(TC_WORK_DIR) --no-print-directory -C $(BASEDIR)/toolchain/syno-$(ARCH)-$(TCVERSION) toolchain >&2 && touch $(WORK_DIR)/.stage0-bootstrap_done)
endif
endif

endif
endif
endif
