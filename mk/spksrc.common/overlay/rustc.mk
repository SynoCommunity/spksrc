###############################################################################
# spksrc.common/overlay/rustc.mk
#
# The rust overlay: available, requested, active. Read by spksrc.common/overlay.mk, last
# of the components: which build is picked depends on OVERLAY_GCC and OVERLAY_GCC_VERSION,
# both set before any component is read.
###############################################################################

# -----------------------------------------------------------------------------
# Every rust overlay the arch ships
# -----------------------------------------------------------------------------
# _OVERLAY_RUSTC_ANY, any version, OVERLAY_RUSTC_VERSION_MISSING and its banner. The version and
# the directory are picked below.
$(eval $(call OVERLAY_COMPONENT_TEMPLATE,RUSTC,rust,select))

# Without those marked BROKEN or DISABLED. All of them are installed (_OVERLAYS_ALL).
_OVERLAY_RUSTC_ENABLED := $(foreach d,$(_OVERLAY_RUSTC_ANY),\
                                    $(if $(wildcard $(d)/BROKEN $(d)/DISABLED),,$(d)))

# -----------------------------------------------------------------------------
# The version: the newest, among those built with the gcc in use
# -----------------------------------------------------------------------------
# A rust is built with one gcc, which its directory names (_rust-1.82_gcc-4.9.3), and a version
# can exist for both: those of the overlay's gcc, and those of the vendor's.
_OVERLAY_RUSTC_ANY_GCC_OVERLAY := $(filter %_gcc-$(OVERLAY_GCC_VERSION),$(_OVERLAY_RUSTC_ANY))
_OVERLAY_RUSTC_ANY_GCC_VENDOR  := $(filter-out %_gcc-$(OVERLAY_GCC_VERSION),$(_OVERLAY_RUSTC_ANY))

# With the gcc overlay on, those built with it where the arch has any, else the vendor's. The
# version is chosen among these alone, as the directory is below: the newest of all could
# exist for the other gcc only.
_OVERLAY_RUSTC_POOL := $(if $(call is_true,$(OVERLAY_GCC)),\
                            $(or $(_OVERLAY_RUSTC_ANY_GCC_OVERLAY),$(_OVERLAY_RUSTC_ANY_GCC_VENDOR)),\
                            $(_OVERLAY_RUSTC_ANY_GCC_VENDOR))
# syno-qoriq-6.2.4_rust-1.98_gcc-8.5 -> 1.98, each once.
_OVERLAY_RUSTC_POOL_NAMES    := $(patsubst $(_OVERLAY_TC)_rust-%,%,$(notdir $(_OVERLAY_RUSTC_POOL)))
_OVERLAY_RUSTC_POOL_VERSIONS := $(sort $(foreach v,$(_OVERLAY_RUSTC_POOL_NAMES),$(firstword $(subst _gcc-, ,$(v)))))

# Unless one is set, by the command line, the environment or a Makefile. Immediate (:=), not
# '?=': finding the newest runs a shell, once.
ifeq ($(origin OVERLAY_RUSTC_VERSION),undefined)
OVERLAY_RUSTC_VERSION := $(call _overlay_newest,$(_OVERLAY_RUSTC_POOL_VERSIONS))
_OVERLAY_RUSTC_VERSION_DEFAULTED := 1
endif

# -----------------------------------------------------------------------------
# The directory: that version, built with the gcc in use
# -----------------------------------------------------------------------------
_OVERLAY_RUSTC_VERSION_DIRS := $(call overlay_dirs,$(_OVERLAY_TC)_rust-$(OVERLAY_RUSTC_VERSION)_gcc-*)
_OVERLAY_RUSTC_GCC_OVERLAY  := $(filter %_gcc-$(OVERLAY_GCC_VERSION),$(_OVERLAY_RUSTC_VERSION_DIRS))
_OVERLAY_RUSTC_GCC_VENDOR   := $(filter-out %_gcc-$(OVERLAY_GCC_VERSION),$(_OVERLAY_RUSTC_VERSION_DIRS))

# With the gcc overlay on, the one built with it, else the vendor's: same glibc, so it works,
# where no rust overlay would not. With it off, the vendor's alone: the other was built
# with a gcc this build does not use.
_OVERLAY_RUSTC_DIR := $(if $(call is_true,$(OVERLAY_GCC)),\
                           $(or $(_OVERLAY_RUSTC_GCC_OVERLAY),$(_OVERLAY_RUSTC_GCC_VENDOR)),\
                           $(_OVERLAY_RUSTC_GCC_VENDOR))

# -----------------------------------------------------------------------------
# The Rust link through the binutils overlay's ld
# -----------------------------------------------------------------------------
# Only that link: C keeps the vendor's. On with a rust overlay, or where the binutils overlay is
# not the vendor's version: it is then newer, as no older one is made. Lazy:
# TC_BINUTILS_VENDOR comes later.
RUSTC_LINK_VIA_BINUTILS_OVERLAY ?= $(if $(strip $(_OVERLAY_RUSTC_DIR)),ON,$(if $(strip $(_OVERLAY_BINUTILS_DIR)),$(if $(filter-out $(or $(TC_BINUTILS_VENDOR),$(TC_BINUTILS)),$(OVERLAY_BINUTILS_VERSION)),ON)))
$(call assert_bool,$(RUSTC_LINK_VIA_BINUTILS_OVERLAY),RUSTC_LINK_VIA_BINUTILS_OVERLAY)

# -----------------------------------------------------------------------------
# Active, or degraded
# -----------------------------------------------------------------------------
# Lazy (=), like the other components'.
_OVERLAY_RUSTC_ON = $(if $(strip $(_OVERLAY_RUSTC_DIR)),$(if $(call is_true,$(OVERLAY_RUSTC)),1))

# Not a failure: the gcc overlay is on, and the rust built with the vendor's gcc is taken for
# lack of another. Worth a banner: rust's std and the C around it have two compilers.
OVERLAY_RUSTC_GCC_FALLBACK = $(if $(call is_true,$(OVERLAY_GCC)),$(if $(strip $(_OVERLAY_RUSTC_GCC_OVERLAY)),,$(if $(strip $(_OVERLAY_RUSTC_GCC_VENDOR)),1)))
