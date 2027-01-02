###############################################################################
# spksrc.common/overlay.mk
#
# Decides which overlays a build uses. Read by spksrc.common.mk, so by the toolchains and the
# packages alike: both get the same answers from the same expressions.
#
# Three questions, kept apart:
#
#   AVAILABLE  does this (arch, DSM) ship a consumer dir?   _OVERLAY_<c>_DIR
#   REQUESTED  did the caller ask for it?                   OVERLAY_<c>
#   ACTIVE     both of the above                            _OVERLAY_<c>_ON
#
# Variables by role -- <c> is RUSTC, BINUTILS or GCC:
#
#   contract  _OVERLAY_<c>_DIR        consumer dir, empty when the arch ships none
#             OVERLAY                 ON or OFF: every switch below at once
#             OVERLAY_<c>             the switch (local.mk / environment / command line)
#             OVERLAY_<c>_VERSION     which build of it to select, the newest by default
#             _OVERLAY_<c>_ON         requested AND available
#             OVERLAY_BINUTILS_ASKED  OVERLAY_BINUTILS as the first make was given it,
#                                     carried to every sub-make: 0 is refused beside gcc
#             OVERLAY_GCC_ASKED       OVERLAY_GCC before gcc.mk turns it off for packages, for
#                                     make overlay to show. Goes with #7391
#
#   degraded  OVERLAY_BINUTILS_MISSING      wanted, arch ships none
#             OVERLAY_GCC_NO_BINUTILS       wanted, but no binutils overlay to drive
#             OVERLAY_RUSTC_GCC_FALLBACK    the vendor-gcc rust taken for the gcc overlay
#             OVERLAY_<c>_VERSION_MISSING   ships one, but not that version
#             OVERLAY_WARN_<c>_<state>      the matching banner text
#
#   refused   OVERLAY_BINUTILS_REFUSED      OVERLAY_BINUTILS=OFF asked beside an active gcc
#             _OVERLAY_VERSIONS_MISSING     the overlays whose version asked for is not there
#
#   shared    _OVERLAYS_ALL                 every overlay dir of the arch, installed with it
#             RUSTC_LINK_VIA_BINUTILS_OVERLAY
#                                           the Rust link through the binutils overlay ld
#             overlay_binutils_version      $(call ...,<vendor>): the as/ld version in use
#             overlay_warn                  $(call ...,<C>,<states>): the banner to print
#
#   created by OVERLAY_COMPONENT_TEMPLATE, for every <c> -- no assignment to search for:
#             _OVERLAY_<c>_ANY, OVERLAY_<c>_VERSION_MISSING and its OVERLAY_WARN_<c>_...;
#             OVERLAY_<c>_VERSION and _OVERLAY_<c>_DIR too, but for RUSTC (rustc.mk)
#
#   internal  _OVERLAY_TC                the toolchain dir name
#             _OVERLAY_<c>_ANY           any version, ignoring OVERLAY_<c>_VERSION
#             _OVERLAY_BINUTILS_WANTED   global overlay, the narrow rust link, or a
#                                        gcc overlay (which has no as/ld of its own)
#             _OVERLAY_BINUTILS_PKG_VERS the global overlay's PKG_VERS, when it is on
#             _OVERLAY_RUSTC_*           the rust candidates, by version and gcc variant
#
# One file per component in spksrc.common/overlay/, read in this order: binutils.mk, gcc.mk,
# rustc.mk, then warnings.mk, the text of the banners. An immediate (:=) value needs what
# comes before it; a lazy (=) one is read once all are in, so _OVERLAY_BINUTILS_ON may test
# _OVERLAY_GCC_ON.
#
# The recipes (printing the banners, writing the drivers) are in spksrc.toolchain/overlay/: this
# file is read by every package.
###############################################################################

# -----------------------------------------------------------------------------
# The toolchain
# -----------------------------------------------------------------------------
# Both suffixes are set before spksrc.common.mk is read. Not TC_ARCH, which can be a whole list.
_OVERLAY_TC := syno$(or $(TC_ARCH_SUFFIX),$(ARCH_SUFFIX))

# -----------------------------------------------------------------------------
# Defaults: which overlays are on
# -----------------------------------------------------------------------------
# OVERLAY           the master switch: what the others are when not set. Given on the command
#                   line or in the environment, it goes over those of local.mk too.
#
# OVERLAY_RUSTC     our own rustc and its synology triple. OFF is for diagnosis only: an arch
#                   ships one because rustup's std does not fit it.
# OVERLAY_BINUTILS  as/ld for every compile, beside the vendor gcc too. The gcc overlay turns it
#                   on anyway, and asking OFF beside it stops the build.
# OVERLAY_GCC       a recent gcc beside the vendor's. Nothing where the arch ships none. Until
#                   #7391, OVERLAY=ON leaves it off.
#
# Each takes ON or OFF, 1 or 0 as well (macros/bool.mk).
#
# Set before the components: the rust pool and _OVERLAY_RUSTC_DIR (rustc.mk) are immediate
# (:=) and read OVERLAY_GCC, so a `?=` after them would leave them seeing an unset switch
# while everything later sees the default. gcc.mk turns OVERLAY_GCC off for packages.
OVERLAY          ?= ON
$(call assert_bool,$(OVERLAY),OVERLAY)
# Given for this run: the switches of local.mk go, not those given with it
ifneq ($(filter environment command,$(firstword $(origin OVERLAY))),)
$(foreach v,OVERLAY_RUSTC OVERLAY_BINUTILS $(if $(call is_true,$(OVERLAY)),,OVERLAY_GCC),\
  $(if $(filter environment command,$(firstword $(origin $(v)))),,$(eval undefine $(v))))
endif
OVERLAY_RUSTC    ?= $(call on_off,$(OVERLAY))
OVERLAY_BINUTILS ?= $(call on_off,$(OVERLAY))
OVERLAY_GCC      ?= OFF
# Without the rust overlay, its link leaves the binutils one too
ifeq ($(or $(call is_true,$(OVERLAY)),$(call is_true,$(OVERLAY_RUSTC))),)
RUSTC_LINK_VIA_BINUTILS_OVERLAY ?= OFF
endif
# A typo must not read as "off": anything neither true nor false (macros.mk) stops here.
$(foreach v,OVERLAY_RUSTC OVERLAY_BINUTILS OVERLAY_GCC,$(call assert_bool,$($(v)),$(v)))

_OVERLAY_MK_DIR := $(dir $(lastword $(MAKEFILE_LIST)))overlay

# -----------------------------------------------------------------------------
# What every component has: directories, version, banner
# -----------------------------------------------------------------------------
# $(eval $(call OVERLAY_COMPONENT_TEMPLATE,<C>,<dir>[,select])), first thing in each
# component file, <C> its upper-case name and <dir> its overlay directory name. Creates:
#
#   _OVERLAY_<C>_ANY                  every <dir> dir the arch ships, any version
#   OVERLAY_<C>_VERSION               the newest of them, unless already set
#   _OVERLAY_<C>_DIR                  the one of OVERLAY_<C>_VERSION
#   OVERLAY_<C>_VERSION_MISSING       ships one, but not that version
#   OVERLAY_WARN_<C>_VERSION_MISSING  the banner for it (warnings.mk)
#
# OVERLAY_<C>_VERSION is as in the directory's name (_rust-1.82_gcc-4.9.3), not its PKG_VERS
# (1.82.0). select: the component picks its version and directory itself (rust, by gcc).
define OVERLAY_COMPONENT_TEMPLATE
_OVERLAY_$(1)_ANY := $$(call overlay_dirs,$$(_OVERLAY_TC)_$(2)-*)
ifeq ($(3)$$(origin OVERLAY_$(1)_VERSION),undefined)
OVERLAY_$(1)_VERSION := $$(call _overlay_newest,$$(patsubst $$(_OVERLAY_TC)_$(2)-%,%,$$(notdir $$(_OVERLAY_$(1)_ANY))))
_OVERLAY_$(1)_VERSION_DEFAULTED := 1
endif
$(if $(3),,_OVERLAY_$(1)_DIR := $$(call overlay_dirs,$$(_OVERLAY_TC)_$(2)-$$(OVERLAY_$(1)_VERSION)))
OVERLAY_$(1)_VERSION_MISSING = $$(if $$(_OVERLAY_$(1)_ANY),$$(if $$(strip $$(_OVERLAY_$(1)_DIR)),,1))
OVERLAY_WARN_$(1)_VERSION_MISSING = $$(call overlay_warn_version_missing,$(2),OVERLAY_$(1)_VERSION,$$(OVERLAY_$(1)_VERSION),$$(_OVERLAY_$(1)_ANY))
endef

# The newest of a list of versions; sorting forks a shell, so only when there are two.
_overlay_newest = $(if $(word 2,$(1)),$(firstword $(shell printf '%s\n' $(1) | sort -Vr)),$(1))

# -----------------------------------------------------------------------------
# The components
# -----------------------------------------------------------------------------
# What only one of them has, and when it is active, is in its own file.
include $(_OVERLAY_MK_DIR)/binutils.mk
include $(_OVERLAY_MK_DIR)/gcc.mk
include $(_OVERLAY_MK_DIR)/rustc.mk

# The overlays in use whose OVERLAY_<C>_VERSION names a version the arch does not ship; empty
# when all is well. Only a list, nothing stops here: stage0.mk ends a build with an error when
# it is not empty, and lets the goals that only read (help, clean, check...) go on.
_OVERLAY_VERSIONS_MISSING = $(strip $(foreach c,BINUTILS GCC RUSTC,\
                              $(if $(and $(OVERLAY_$(c)_VERSION),$(OVERLAY_$(c)_VERSION_MISSING),\
                                     $(or $(call is_true,$(OVERLAY_$(c))),$(if $(filter BINUTILS,$(c)),$(_OVERLAY_BINUTILS_WANTED)))),$(c))))

# -----------------------------------------------------------------------------
# What spans the components
# -----------------------------------------------------------------------------
# Every overlay of the arch, installed and cleaned with its toolchain whether a build uses it
# or not. binutils first: the gcc overlay links its as/ld when it installs.
_OVERLAYS_ALL := $(_OVERLAY_BINUTILS_ANY) $(_OVERLAY_GCC_ANY) $(_OVERLAY_RUSTC_ENABLED)

# Those of them this build uses, for their status line.
_OVERLAYS_ACTIVE = $(foreach c,BINUTILS GCC RUSTC,$(if $(_OVERLAY_$(c)_ON),$(firstword $(_OVERLAY_$(c)_DIR))))

# The version of the as/ld the binutils overlay gives every compile, asked for or brought by
# the gcc overlay. Empty when it is off. Immediate, and after gcc.mk: settled before stage0.mk
# reads the work dir's tc_vars.mk.
_OVERLAY_BINUTILS_PKG_VERS := $(if $(or $(call is_true,$(OVERLAY_BINUTILS)),$(_OVERLAY_GCC_ON)),$(call read_makefile_var,$(firstword $(_OVERLAY_BINUTILS_DIR))/Makefile,PKG_VERS))

# The as/ld version in use, given the vendor's. One macro for its two callers, which have the
# vendor's from different places: tc-capability.mk, so that MIN_BINUTILS_VERSION is compared
# with the ld a build takes, and spksrc.toolchain/tc_vars.mk.
overlay_binutils_version = $(or $(strip $(_OVERLAY_BINUTILS_PKG_VERS)),$(strip $(1)))

# -----------------------------------------------------------------------------
# The same choice in every sub-make
# -----------------------------------------------------------------------------
# On the command line of the sub-makes that resolve a toolchain within this package (FWRD_ARGS,
# made from FWRD_VARS in spksrc.common.mk): it outranks an 'OVERLAY_x = ...' in a dependency's
# Makefile, so one compiler builds the tree. Not in FWRD_ARGS_SPK: an spk built as another's
# meta has its own work dir, and decides for itself. RUSTC_LINK_VIA_BINUTILS_OVERLAY is not
# passed on: the sub-make finds it from the overlay dirs.
FWRD_VARS += OVERLAY OVERLAY_RUSTC OVERLAY_BINUTILS OVERLAY_GCC OVERLAY_BINUTILS_ASKED OVERLAY_GCC_ASKED

# The versions, in the environment only: objects from gcc 4.3.7 do not mix with gcc 8.5 C++, so
# the first make's choice holds everywhere. Only once they have a value: a toolchain consumer
# dir resolves none, and an empty one exported would switch the overlay off below it.
$(foreach c,BINUTILS GCC RUSTC,$(if $(strip $(OVERLAY_$(c)_VERSION)),$(eval export OVERLAY_$(c)_VERSION)))

# The switches in the environment too, for the sub-makes that start with MAKEFLAGS= and no
# FWRD_ARGS: wheels, crossenv, publish.
export OVERLAY OVERLAY_RUSTC OVERLAY_BINUTILS OVERLAY_GCC OVERLAY_BINUTILS_ASKED OVERLAY_GCC_ASKED

# -----------------------------------------------------------------------------
# What to say, and what to refuse
# -----------------------------------------------------------------------------
# overlay_warn prints the first of the states a component lists: their order is their priority.
include $(_OVERLAY_MK_DIR)/warnings.mk

# Once every component is in: this reads _OVERLAY_GCC_ON.
ifneq ($(OVERLAY_BINUTILS_REFUSED),)
$(info ===>  *********************************************************************)
$(info ===>  *** OVERLAY_BINUTILS=$(OVERLAY_BINUTILS_ASKED) cannot be honoured for [$(_OVERLAY_TC)]:)
$(info ===>  *** the gcc $(OVERLAY_GCC_VERSION) overlay is active, and drives as/ld through)
$(info ===>  *** binutils $(OVERLAY_BINUTILS_VERSION) -- the vendor ones cannot assemble what it emits.)
$(info ===>  *** For the vendor as/ld, set OVERLAY_GCC=OFF as well.)
$(info ===>  *********************************************************************)
$(error OVERLAY_BINUTILS=$(OVERLAY_BINUTILS_ASKED) and the gcc overlay cannot be used together)
endif
