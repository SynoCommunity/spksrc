###############################################################################
# spksrc.rules/overlay.mk
#
# make overlay / overlay-<arch>-<tcvers>: what each overlay resolves to, in detail.
# overlay-brief: the same in two lines, which an arch build starts with (supported.mk).
# The decisions themselves are in spksrc.common/overlay.mk; report.py prints them.
# Included by supported.mk.
###############################################################################

# What the overlay views and check's toolchain line print: the toolchain, and per component
# what spksrc.common/overlay.mk decided -- shipped (_ANY), on, the switch, the version and how
# it was chosen -- with the work dir's tc_vars.overlay.mk against this run.
_ovl_asked_GCC       = $(call is_true,$(OVERLAY_GCC_ASKED))
_ovl_true_BINUTILS   = $(call is_true,$(OVERLAY_BINUTILS))
_ovl_vendor_binutils = $(call read_makefile_var,$(_TC_CAP_MK),TC_BINUTILS)
_ovl_vars = NAME REPORT_TARGET WORK_DIR TC_GCC TC_GCC_VENDOR TC_GLIBC TC_KERNEL TC_BINUTILS TC_RUSTC \
	_OVERLAY_TC _OVERLAY_RUSTC_DIR OVERLAY_GCC_ASKED _ovl_asked_GCC _ovl_true_BINUTILS \
	$(foreach c,BINUTILS GCC RUSTC,_OVERLAY_$(c)_ANY _OVERLAY_$(c)_ON OVERLAY_$(c) OVERLAY_$(c)_VERSION \
	  _OVERLAY_$(c)_VERSION_DEFAULTED OVERLAY_$(c)_VERSION_MISSING TC_OVERLAY_$(c)_ON) \
	OVERLAY_BINUTILS_MISSING OVERLAY_GCC_NO_BINUTILS OVERLAY_RUSTC_GCC_FALLBACK RUSTC_LINK_VIA_BINUTILS_OVERLAY \
	_TC_VARS_OVERLAY_EXISTED _TC_VARS_OVERLAY_CHANGED

.PHONY: overlay
overlay:
	@{ $(call report_vars,$(_ovl_vars) _ovl_vendor_binutils) } | $(REPORT) overlay

overlay-%:
	@$(MAKE) --no-print-directory overlay \
	    ARCH=$(firstword $(subst -, ,$*)) TCVERSION=$(lastword $(subst -, ,$*))

.PHONY: overlay-brief
overlay-brief:
	@{ $(call report_vars,$(_ovl_vars)) } | $(REPORT) overlay-brief
