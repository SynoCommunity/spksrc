###############################################################################
# spksrc.rules/gates.mk
#
# Why this package refuses this arch: every rule, written once, as the reason to print.
# Empty when it accepts the arch. Two readers, which so always agree:
#
#   pre-check.mk         stops a build on it
#   dependency-tree.mk   reports it during a walk, which make check and the pre-check read
#
#   _why_unsupported     what they read: every reason below, comma-joined
#     _why_disabled      a BROKEN or DISABLED file in its directory
#     _why_kernel        a kernel to build against, and none for the arch
#     TC_CAPABILITY_UNSUPPORTED  the toolchain is too old (MIN_*, common/tc-capability.mk)
#     _why_arch_list     UNSUPPORTED_ARCHS, UNSUPPORTED_ARCHS_TCVERSION
#     _why_dsm           REQUIRED_MIN_DSM, REQUIRED_MAX_DSM, REQUIRED_MIN_SRM
#     _why_installer     INSTALLER_SCRIPT, which DSM 7 does not run
#
# All lazy (=): the pre-check reads them before the package's DEPENDS are resolved, a walk
# after. A reason has no comma of its own, and is echoed between double quotes.
###############################################################################

# Both files are treated alike.
_why_disabled   = $(if $(wildcard BROKEN),broken package,$(if $(wildcard DISABLED),disabled package))

# With modules, a generic arch builds them for each of its sub-archs that has a kernel:
# KERNEL_DEPEND, from kernel/dependency.mk, which is read after the pre-check. A toolchain may
# come without its kernel (kernel/syno-<arch>-<version>).
_why_kernel     = $(if $(strip $(REQUIRE_KERNEL)),$(if $(strip $(REQUIRE_KERNEL_MODULE)),$(if $(TCVERSION),$(_why_modules)),\
                    $(if $(filter $(ARCH),$(GENERIC_ARCHS)),REQUIRE_KERNEL without REQUIRE_KERNEL_MODULE on a generic arch)))
_why_modules    = $(if $(filter $(ARCH),$(GENERIC_ARCHS)),\
                    $(if $(filter undefined,$(origin KERNEL_DEPEND)),,$(if $(strip $(KERNEL_DEPEND)),,no kernel source for its sub-archs)),\
                    $(if $(filter $(ARCH)-$(TCVERSION),$(AVAILABLE_KERNEL)),,no kernel source for $(ARCH)-$(TCVERSION)))

# The list says where a package fails, never why, and is often added by an include: whoever
# adds the archs adds UNSUPPORTED_ARCHS_REASON too.
_why_arch_list  = $(call comma_append,\
                    $(if $(filter $(ARCH),$(UNSUPPORTED_ARCHS)),unsupported arch$(_why_reason)),\
                    $(if $(filter $(ARCH)-$(TCVERSION),$(UNSUPPORTED_ARCHS_TCVERSION)),unsupported arch-tcversion$(_why_reason)))
_why_reason     = $(if $(strip $(UNSUPPORTED_ARCHS_REASON)), ($(strip $(UNSUPPORTED_ARCHS_REASON))))

# A TCVERSION under 3.0 is a SRM.
_why_dsm        = $(if $(and $(TCVERSION),$(strip $(REQUIRED_MIN_DSM)$(REQUIRED_MAX_DSM)$(REQUIRED_MIN_SRM))),\
                    $(if $(call version_ge,$(TCVERSION),3.0),$(_why_dsm_window),$(_why_srm)))
_why_dsm_window = $(call comma_append,\
                    $(if $(REQUIRED_MIN_DSM),$(if $(call version_lt,$(TCVERSION),$(REQUIRED_MIN_DSM)),DSM $(TCVERSION) < $(REQUIRED_MIN_DSM))),\
                    $(if $(REQUIRED_MAX_DSM),$(if $(call version_gt,$(TCVERSION),$(REQUIRED_MAX_DSM)),DSM $(TCVERSION) > $(REQUIRED_MAX_DSM))))
_why_srm        = $(if $(REQUIRED_MIN_SRM),$(if $(call version_lt,$(TCVERSION),$(REQUIRED_MIN_SRM)),SRM $(TCVERSION) < $(REQUIRED_MIN_SRM)))

_why_installer  = $(if $(and $(strip $(INSTALLER_SCRIPT)),$(TCVERSION)),\
                    $(if $(call version_ge,$(TCVERSION),7.0),INSTALLER_SCRIPT cannot be used on DSM $(TCVERSION)))

_why_unsupported = $(strip $(call comma_append,$(call comma_append,$(call comma_append,$(call comma_append,$(call comma_append,\
                     $(_why_disabled),$(strip $(_why_kernel))),$(TC_CAPABILITY_UNSUPPORTED)),$(strip $(_why_arch_list))),$(strip $(_why_dsm))),$(strip $(_why_installer))))
