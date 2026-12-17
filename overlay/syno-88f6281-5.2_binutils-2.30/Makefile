PKG_VERS = 2.30
PKG_REV  = v4

# The vendor gcc defaults to -mcpu=marvell-f, unknown to as 2.30: its drivers ask for the
# same code, unless the caller picks a cpu or arch itself.
OVERLAY_BINUTILS_GCC_VENDOR_CPU = -march=armv5te -mtune=marvell-f

include ../../mk/spksrc.overlay.mk
