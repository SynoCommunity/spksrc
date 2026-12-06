###############################################################################
# spksrc.common/macros/version.mk
#
# Version comparisons, through GNU sort -V.
###############################################################################

# Macro: compare two versions
#
#   $(call version_ge,$(TC_GCC),5)   $(call version_lt,$(TC_KERNEL),3.2)
#
# 1 when the relation holds, empty otherwise, for $(if) and ifeq. version_le and version_ge
# hold for equal versions, version_lt and version_gt do not.
version_le = $(call _vm,le,$(1),$(2))
version_ge = $(call _vm,ge,$(1),$(2))
version_lt = $(call _vm,lt,$(1),$(2))
version_gt = $(call _vm,gt,$(1),$(2))

# Remembered per make process: common.mk is read several times per parse, and the same
# pairs come back at each read. A pair that cannot name a variable is compared every time.
_vm_key = _VM_$(1)_$(subst :,_,$(subst =,_,$(subst \#,_,$(strip $(2))_$(strip $(3)))))
_vm_ok  = $(filter 1,$(words $(call _vm_key,$(1),$(2),$(3))))
_vm     = $(if $(_vm_ok),$(if $(filter undefined,$(origin $(call _vm_key,$(1),$(2),$(3)))),$(eval $(call _vm_key,$(1),$(2),$(3)) := $(call _vm_$(1),$(2),$(3))))$($(call _vm_key,$(1),$(2),$(3))),$(call _vm_$(1),$(2),$(3)))
_vm_le  = $(shell if printf '%s\n' "$(1)" "$(2)" | sort -VC ; then echo 1; fi)
_vm_ge  = $(shell if printf '%s\n' "$(1)" "$(2)" | sort -VCr ; then echo 1; fi)
_vm_lt  = $(shell if [ "$(1)" != "$(2)" ] && printf "%s\n" "$(1)" "$(2)" | sort -VC ; then echo 1; fi)
_vm_gt  = $(shell if [ "$(1)" != "$(2)" ] && printf "%s\n" "$(1)" "$(2)" | sort -VCr ; then echo 1; fi)
