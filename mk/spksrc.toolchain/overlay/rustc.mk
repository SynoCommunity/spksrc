###############################################################################
# spksrc.toolchain/overlay/rustc.mk
#
# The rust overlay, on the toolchain's side: the rustup toolchain (TC_RUSTUP_TOOLCHAIN) and the
# target (RUST_TARGET) a build takes, and its link flags. spksrc.common/overlay.mk decides
# whether it is used.
#
# An arch ships one where rustup has no std that fits: none at all (PowerPC e500: qoriq,
# ppc853x), or one built for a newer glibc than DSM's (88f6281). Built by
# native/rustc-<vers>, and published:
#   make -C native/rustc-<vers> arch-<arch>-<vers>
###############################################################################

# -----------------------------------------------------------------------------
# Say when the overlay asked for is not there
# -----------------------------------------------------------------------------
# Run by tcvars, like overlay-binutils-warn: the switches are each package's choice.
.PHONY: overlay-rustc-warn
overlay-rustc-warn:
	@$(call overlay_warn,RUSTC,VERSION_MISSING GCC_FALLBACK)

# -----------------------------------------------------------------------------
# The target and the toolchain, for an arch that ships a rust overlay
# -----------------------------------------------------------------------------
ifneq ($(strip $(_OVERLAY_RUSTC_DIR)),)

# RUST_TARGET, the triple rustup knows. tc_vars.mk includes this again.
include ../../mk/spksrc.cross/env-rust.mk

# The overlay's own triple has 'synology' for 'unknown', and is described by a JSON target spec.
# Its toolchain is linked into rustup under a name with the arch, the DSM and the gcc.
_RUST_BASE_TARGET := $(RUST_TARGET)
_RUST_SYNO_TARGET := $(subst -unknown-,-synology-,$(RUST_TARGET))
# That gcc is the one the rust was built with, from its directory's name (_gcc-8.5), as
# spksrc.overlay/rust.mk links it: TC_GCC is the build's, and can be another.
_RUST_GCC   = $(lastword $(subst _gcc-, ,$(notdir $(firstword $(_OVERLAY_RUSTC_DIR)))))
_RUST_TC_ID = $(TC_RUSTC)-$(_RUST_SYNO_TARGET)-$(TC_ARCH)-$(TC_VERS)-gcc$(_RUST_GCC)

ifeq ($(_OVERLAY_RUSTC_ON),1)
# On, the default: our own toolchain and triple.
RUST_TARGET        := $(_RUST_SYNO_TARGET)
TC_RUSTUP_TOOLCHAIN = $(_RUST_TC_ID)
# rustc loads a target spec from RUST_TARGET_PATH, from 1.95 on only with this option. In the
# target's flags, so cargo's own 'rustc --print' has it too. Ours is a dev build: it takes -Z.
RUSTFLAGS          += -Zunstable-options
else
# Off: rustup's own, which works only where it ships a std for this target.
RUST_TARGET        := $(_RUST_BASE_TARGET)
TC_RUSTUP_TOOLCHAIN = $(TC_RUSTC)
endif

# Where the gcc has libatomic, the spec declares 64-bit atomics (native-toolchain/rustc.mk, same
# test): they become calls the link has to resolve. Lazy (=): the test runs the cross gcc,
# which is not there while the toolchain installs.
RUSTFLAGS += $(if $(TC_HAS_LIBATOMIC),-Clink-arg=-latomic)

endif # custom-rust arch (_OVERLAY_RUSTC_DIR)

# -----------------------------------------------------------------------------
# The Rust link through the overlay's ld
# -----------------------------------------------------------------------------
# For any arch that ships a binutils overlay, whichever rust it takes. The linker stays the
# cross gcc, which takes its ld from -B: gcc has no -fuse-ld before 4.8.
ifeq ($(RUSTC_LINK_VIA_BINUTILS_OVERLAY),1)
ifneq ($(strip $(_OVERLAY_BINUTILS_DIR)),)
RUSTFLAGS += -Clink-arg=-B$(OVERLAY_BINUTILS_SHIM)
endif
endif
