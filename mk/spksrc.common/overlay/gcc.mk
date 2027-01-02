###############################################################################
# spksrc.common/overlay/gcc.mk
#
# The gcc overlay: available, requested, active. Read by spksrc.common/overlay.mk, after
# binutils.mk: this one is active only beside an available binutils overlay.
###############################################################################

# To remove with #7391, which sets the default to ON (overlay.mk): off outside native/, where
# native/rustc-1.98 builds with it, so packages compile with the vendor gcc. Ahead of rustc.mk,
# which picks the rust made for the gcc in use. OVERLAY_GCC_ASKED keeps what the first make
# was asked, for make overlay to show as N/A.
ifeq ($(origin OVERLAY_GCC_ASKED),undefined)
OVERLAY_GCC_ASKED := $(OVERLAY_GCC)
endif
ifneq ($(call tree),native)
override OVERLAY_GCC := OFF
endif

# _OVERLAY_GCC_ANY, OVERLAY_GCC_VERSION, _OVERLAY_GCC_DIR, OVERLAY_GCC_VERSION_MISSING and
# its banner.
$(eval $(call OVERLAY_COMPONENT_TEMPLATE,GCC,gcc))

# GCC additionally requires binutils to be available: it drives as/ld through -B into that
# overlay's shim, and the vendor ones cannot assemble what a modern gcc emits.
_OVERLAY_GCC_ON = $(if $(strip $(_OVERLAY_GCC_DIR)),$(if $(strip $(_OVERLAY_BINUTILS_DIR)),$(if $(call is_true,$(OVERLAY_GCC)),1)))

# Degraded state (spksrc.common/overlay.mk): no binutils to drive.
OVERLAY_GCC_NO_BINUTILS = $(if $(strip $(_OVERLAY_GCC_DIR)),$(if $(strip $(_OVERLAY_BINUTILS_DIR)),,$(if $(call is_true,$(OVERLAY_GCC)),1)))
