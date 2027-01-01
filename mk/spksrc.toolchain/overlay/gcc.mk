###############################################################################
# spksrc.toolchain/overlay/gcc.mk
#
# The gcc overlay, on the toolchain's side: a recent gcc beside the vendor's, its drivers told
# apart by their suffix (gcc-8.5). spksrc.common/overlay.mk decides whether it is used.
#
# It has no as/ld: they are the binutils overlay's, given by -B, so each can be built again
# without the other. What a build needs of it is elsewhere:
#   spksrc.toolchain/tc_vars.mk    its drivers: TC_GCC_OVERLAY_PATH, TC_GCC_SUFFIX
#   spksrc.toolchain/tc-flags.mk   its headers and runtimes, ahead of the vendor's
#
# Built by native/gcc-<ver>, and published: overlay/syno-<arch>-<dsm>_gcc-<ver> downloads it,
# with the toolchain (spksrc.toolchain.mk), so no build compiles it again.
###############################################################################

# -----------------------------------------------------------------------------
# Say when the overlay asked for is not there
# -----------------------------------------------------------------------------
# Run by tcvars, like overlay-binutils-warn: the switches are each package's choice.
.PHONY: overlay-gcc-warn
overlay-gcc-warn:
	@$(call overlay_warn,GCC,VERSION_MISSING NO_BINUTILS)
