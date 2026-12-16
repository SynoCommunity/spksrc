###############################################################################
# spksrc.common/tc-capability.mk
#
# What a package needs from a toolchain, declared as a floor rather than as a list of the
# architectures where it fails:
#
#   MIN_GLIBC_VERSION  = 2.20   needs glibc 2.20 or newer
#   MIN_KERNEL_VERSION = 3.10   needs a 3.10 or newer kernel
#   MIN_GCC_VERSION    = 8      needs gcc 8 or newer
#   MIN_BINUTILS_VERSION = 2.20 needs binutils 2.20 or newer (as/ld)
#   MIN_RUSTC_BINUTILS_VERSION = 2.30  needs that ld for the Rust link
#   MIN_RUSTC_VERSION  = 1.85   needs rustc 1.85 or newer
#   REQUIRE_64BIT      = 1      needs a 64-bit target
#
# An UNSUPPORTED_ARCHS list says where a package fails, not why, and has to be checked again
# each time a toolchain moves. A floor stays right on its own.
#
# A floor REFUSES the arch: a failed one adds its reason to TC_CAPABILITY_UNSUPPORTED, one
# of the rules of rules/gates.mk, next to UNSUPPORTED_ARCHS. A package that must instead
# CHOOSE between versions of itself (the cross/<pkg> virtuals) compares TC_GCC, TC_GLIBC,
# TC_KERNEL or TC_RUSTC with version_ge directly.
###############################################################################

# -----------------------------------------------------------------------------
# Does this toolchain's gcc ship libatomic?
# -----------------------------------------------------------------------------
# Ask it: a gcc too old to have it also predates __atomic_* and never needs it. The gcc a build
# uses: the overlay's has libatomic where the vendor's predates it, and emits the calls. Lazy
# (=), as it runs the cross gcc. Outside the ARCH guard: the native producers have no ARCH.
_TC_LIBATOMIC_CC = $(if $(_OVERLAY_GCC_ON),$(firstword $(_OVERLAY_GCC_DIR))/work/install/usr/local/bin/$(TC_PREFIX)gcc-$(OVERLAY_GCC_VERSION),$(TC_WORK_DIR)/$(TC_TARGET)/bin/$(TC_PREFIX)gcc)
TC_HAS_LIBATOMIC = $(if $(filter /%,$(shell $(_TC_LIBATOMIC_CC) -print-file-name=libatomic.so 2>/dev/null)),1)

ifneq ($(strip $(ARCH))$(strip $(TCVERSION)),)

# -----------------------------------------------------------------------------
# The versions of this toolchain
# -----------------------------------------------------------------------------
# Read from its Makefile, so a package can gate on them before anything is built, whatever
# the state of the toolchain.
_TC_CAP_MK := $(BASEDIR)/toolchain/syno-$(ARCH)-$(TCVERSION)/Makefile

# All in one pass, as "KEY=value" words, once per process.
_tc_cap_read = $(shell sed -n 's/^\(TC_GCC\|TC_GLIBC\|TC_KERNEL\|TC_BINUTILS\) *= *\(.*\)/\1=\2/p' $(1) 2>/dev/null)
_TC_CAP_DECL := $(call memo,_tc_cap_read,$(_TC_CAP_MK))
_tc_cap_of    = $(patsubst $(1)=%,%,$(filter $(1)=%,$(_TC_CAP_DECL)))
TC_GLIBC    := $(call _tc_cap_of,TC_GLIBC)
TC_KERNEL   := $(call _tc_cap_of,TC_KERNEL)

# TC_GCC and TC_BINUTILS are the compiler and the as/ld a build uses: the overlay's when it is
# on, or a floor would refuse an arch the overlay has just equipped. TC_<X>_VENDOR is always
# the version Synology ships.
TC_GCC_VENDOR := $(call _tc_cap_of,TC_GCC)
TC_GCC := $(call overlay_gcc_version,$(TC_GCC_VENDOR))
TC_BINUTILS_VENDOR := $(call _tc_cap_of,TC_BINUTILS)
TC_BINUTILS := $(call overlay_binutils_version,$(TC_BINUTILS_VENDOR))

# -----------------------------------------------------------------------------
# What refuses the arch: the reasons, one after the other
# -----------------------------------------------------------------------------
# An arch can miss several at once, and naming only the last would mislead. comma_append
# (macros.mk) joins them: a reason has no comma of its own, which $(call) would split on.
#
# Emptied first: this file is read several times per build, and the reasons would pile up.
TC_CAPABILITY_UNSUPPORTED :=

# -----------------------------------------------------------------------------
# glibc: a runtime floor
# -----------------------------------------------------------------------------
# A binary linked against a newer glibc than the NAS has does not start: nothing can lift this.
ifneq ($(strip $(MIN_GLIBC_VERSION)),)
ifneq ($(strip $(TC_GLIBC)),)
ifeq ($(call version_ge,$(TC_GLIBC),$(MIN_GLIBC_VERSION)),)
TC_CAPABILITY_UNSUPPORTED := $(call comma_append,$(TC_CAPABILITY_UNSUPPORTED),glibc $(TC_GLIBC) < $(MIN_GLIBC_VERSION) (a runtime floor: no toolchain can lift it))
endif
endif
endif

# -----------------------------------------------------------------------------
# kernel: a runtime floor, like glibc
# -----------------------------------------------------------------------------
# A driver stack calls ioctls the running kernel has or has not: no compiler supplies one.
ifneq ($(strip $(MIN_KERNEL_VERSION)),)
ifneq ($(strip $(TC_KERNEL)),)
ifeq ($(call version_ge,$(TC_KERNEL),$(MIN_KERNEL_VERSION)),)
TC_CAPABILITY_UNSUPPORTED := $(call comma_append,$(TC_CAPABILITY_UNSUPPORTED),kernel $(TC_KERNEL) < $(MIN_KERNEL_VERSION) (a runtime floor: no toolchain can lift it))
endif
endif
endif

# -----------------------------------------------------------------------------
# gcc: the compiler the build takes
# -----------------------------------------------------------------------------
ifneq ($(strip $(MIN_GCC_VERSION)),)
ifneq ($(strip $(TC_GCC)),)
ifeq ($(call version_ge,$(TC_GCC),$(MIN_GCC_VERSION)),)
TC_CAPABILITY_UNSUPPORTED := $(call comma_append,$(TC_CAPABILITY_UNSUPPORTED),gcc $(TC_GCC) < $(MIN_GCC_VERSION))
endif
endif
endif

# -----------------------------------------------------------------------------
# binutils: the assembler and linker the build takes
# -----------------------------------------------------------------------------
# A build-time floor, like gcc: a newer as/ld lifts it. Synology's go from 2.18.50 (2008) to
# 2.38, and an old ld may not know a relocation or a debug format a recent compiler emits.
ifneq ($(strip $(MIN_BINUTILS_VERSION)),)
ifneq ($(strip $(TC_BINUTILS)),)
ifeq ($(call version_ge,$(TC_BINUTILS),$(MIN_BINUTILS_VERSION)),)
TC_CAPABILITY_UNSUPPORTED := $(call comma_append,$(TC_CAPABILITY_UNSUPPORTED),binutils $(TC_BINUTILS) < $(MIN_BINUTILS_VERSION))
endif
endif
endif

# -----------------------------------------------------------------------------
# binutils, for the Rust link alone
# -----------------------------------------------------------------------------
# The binutils overlay's ld under RUSTC_LINK_VIA_BINUTILS_OVERLAY, else the one C links with.
TC_RUSTC_BINUTILS := $(if $(and $(filter 1,$(RUSTC_LINK_VIA_BINUTILS_OVERLAY)),$(strip $(_OVERLAY_BINUTILS_DIR))),$(OVERLAY_BINUTILS_VERSION),$(TC_BINUTILS))

ifneq ($(strip $(MIN_RUSTC_BINUTILS_VERSION)),)
ifneq ($(strip $(TC_RUSTC_BINUTILS)),)
ifeq ($(call version_ge,$(TC_RUSTC_BINUTILS),$(MIN_RUSTC_BINUTILS_VERSION)),)
TC_CAPABILITY_UNSUPPORTED := $(call comma_append,$(TC_CAPABILITY_UNSUPPORTED),rust link binutils $(TC_RUSTC_BINUTILS) < $(MIN_RUSTC_BINUTILS_VERSION))
endif
endif
endif

# -----------------------------------------------------------------------------
# rustc: the version the build takes
# -----------------------------------------------------------------------------
# With the rust overlay on, the PKG_VERS of the one overlay.mk picked; else the toolchain's own
# TC_RUSTC, when it declares one.
_TC_CAP_RUST_MK := $(if $(_OVERLAY_RUSTC_ON),$(wildcard $(firstword $(_OVERLAY_RUSTC_DIR))/Makefile))
ifneq ($(strip $(_TC_CAP_RUST_MK)),)
_TC_CAP_RUSTC := $(call read_makefile_var,$(_TC_CAP_RUST_MK),PKG_VERS)
else
_TC_CAP_RUSTC := $(call read_makefile_var,$(_TC_CAP_MK),TC_RUSTC)
endif

# tc_vars.mk already has it: this only fills in where that file has none. 'stable' then stands
# for the newest, above any floor.
TC_RUSTC ?= $(if $(_OVERLAY_RUSTC_ON),$(_TC_CAP_RUSTC),stable)

ifneq ($(strip $(MIN_RUSTC_VERSION)),)
ifeq ($(call version_ge,$(TC_RUSTC),$(MIN_RUSTC_VERSION)),)
TC_CAPABILITY_UNSUPPORTED := $(call comma_append,$(TC_CAPABILITY_UNSUPPORTED),rustc $(TC_RUSTC) < $(MIN_RUSTC_VERSION))
endif
endif

# -----------------------------------------------------------------------------
# 64-bit: what no toolchain can change
# -----------------------------------------------------------------------------
# Only with an ARCH: an empty one is not in 64bit_ARCHS either, and the passes that have none
# (downloading the sources) must not be refused.
ifeq ($(strip $(REQUIRE_64BIT)),1)
ifneq ($(strip $(ARCH)),)
ifeq (,$(findstring $(ARCH),$(64bit_ARCHS)))
TC_CAPABILITY_UNSUPPORTED := $(call comma_append,$(TC_CAPABILITY_UNSUPPORTED),requires a 64-bit architecture)
endif
endif
endif

endif # ifneq ARCH/TCVERSION
