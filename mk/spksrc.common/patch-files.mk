###############################################################################
# spksrc.common/patch-files.mk
#
# Shared patch selection for package and wheel sources.
#
# $(call patch_files,<dir>) returns the patches under <dir> that apply to the
# current ARCH, TCVERSION, kernel and GCC, using the same layout as package
# patches:
#    <dir>/*.patch
#    <dir>/kernel-<version>/*.patch
#    <dir>/DSM-<version>/*.patch
#    <dir>/DSM-<major>/*.patch
#    <dir>/<arch>-<version>/*.patch
#    <dir>/<arch>/*.patch
#    <dir>/<group>-<version>/*.patch
#    <dir>/<group>/*.patch
#    <dir>/<arch>-gcc<major>/*.patch
#    <dir>/<group>-gcc<major>/*.patch
###############################################################################

ifndef SPKSRC_PATCH_FILES_MK
SPKSRC_PATCH_FILES_MK := 1

_PATCH_GCC = $(addprefix gcc,$(firstword $(subst ., ,$(TC_GCC))))

patch_files = $(sort $(wildcard $(1)/*.patch))
patch_files += $(sort $(wildcard $(1)/kernel-$(subst +,,$(TC_KERNEL))/*.patch))
patch_files += $(sort $(wildcard $(1)/DSM-$(TCVERSION)/*.patch))
patch_files += $(sort $(wildcard $(1)/DSM-$(firstword $(subst ., ,$(TCVERSION)))/*.patch))

ifneq ($(ARCH),)
patch_files += $(sort $(wildcard $(1)/$(ARCH)-$(TCVERSION)/*.patch))
patch_files += $(sort $(wildcard $(1)/$(ARCH)/*.patch))
patch_files += $(if $(_PATCH_GCC),$(sort $(wildcard $(1)/$(ARCH)-$(_PATCH_GCC)/*.patch)))
patch_files += $(foreach group,ARM_ARCHS ARMv5_ARCHS ARMv7_ARCHS ARMv7L_ARCHS ARMv8_ARCHS PPC_ARCHS i686_ARCHS x64_ARCHS, \
	   $(if $(filter $(ARCH),$($(group))), \
	   $(sort $(wildcard $(1)/$(call lower,$(firstword $(subst _, ,$(group))))/*.patch)) \
	   $(sort $(wildcard $(1)/$(call lower,$(firstword $(subst _, ,$(group))))-$(TCVERSION)/*.patch)) \
	   $(if $(_PATCH_GCC),$(sort $(wildcard $(1)/$(call lower,$(firstword $(subst _, ,$(group))))-$(_PATCH_GCC)/*.patch)))))
endif

endif
