###############################################################################
# spksrc.kernel/dependency.mk
#
# Kernel module dependency manager for spksrc.
#
# Purpose:
#  - Determine which kernel architectures require module compilation.
#  - Handle generic architectures (e.g., x64) that contain multiple
#    sub-architectures (e.g., denverton, apollolake). In this case:
#      * Backup tc_vars* cookies for the generic arch
#      * Loop through each sub-architecture and build required kernel modules
#      * Restore the generic arch tc_vars* cookies after processing
#
# This ensures that:
#  - The generic arch environment remains consistent for other package builds
#  - Module builds are executed per sub-arch
#  - Logging and error handling are centralized
#
# Variables:
#   KO_ARCH                : the kernel architecture being processed
#   KO_TCVERSION           : toolchain version for this kernel
#   REQUIRE_KERNEL         : enables dependency processing
#   REQUIRE_KERNEL_MODULE  : list of kernel modules to build
#   GENERIC_ARCHS          : architectures that serve as anchors for multiple sub-archs
#   UNSUPPORTED_ARCHS      : toolchain architectures that cannot be built
#   LEGACY_ARCHS           : fallback list of known architectures
#   KERNEL_DEPEND          : architectures/sub-archs selected for module build
#   KERNEL_DRIVERS         : driver/<pkg> dependencies, built against each of them
#   WORK_DIR               : base working directory
#   ARCH_SUFFIX            : optional suffix for WORK_DIR
#   STATUS_LOG             : centralized build log
#
# Targets:
#   kernel-depend          : process kernel module dependencies
#                           for the current ARCH/generic-ARCH context
#
# Behavior:
#  - Generic architectures are used as anchors to iterate over sub-architectures
#  - Only non-generic sub-architectures are built
#  - Each KERNEL_DRIVERS entry is built right after the kernel of a sub-arch,
#    with that ARCH and TCVERSION (spksrc.driver.mk)
#  - With more than one kernel, the kernel and driver sources of a sub-arch are
#    removed once its modules are installed; its cookies stay, so a later run
#    resumes at the first kernel not built
#  - Each sub-arch build occurs in its own WORK_DIR
#  - Build logs are written to build-<arch>-<tcversion>.log
#  - tc_vars* files are backed up/restored for generic architectures
#  - Called by spksrc.rules/dependency.mk via depend_target if REQUIRE_KERNEL_MODULE is set
###############################################################################

# Find the kernel architecture being processed
KO_ARCH = $(or $(ARCH),$(firstword $(subst -, ,$*)))
KO_TCVERSION = $(or $(TCVERSION),$(word 2,$(subst -, ,$*)))

ifeq ($(strip $(REQUIRE_KERNEL)),1)

ifneq ($(strip $(REQUIRE_KERNEL_MODULE)),)
ENV += REQUIRE_KERNEL_MODULE="$(REQUIRE_KERNEL_MODULE)"

# Add to the dependency list if not a generic arch
ifneq ($(findstring $(KO_ARCH),$(GENERIC_ARCHS)),$(KO_ARCH))
KERNEL_DEPEND = $(KO_ARCH)-$(KO_TCVERSION)

# else only process matching <arch>-<#> that has both a toolchain and a kernel;
# the others are left out of the package's arch list too
else
KERNEL_DEPEND = $(filter $(addsuffix -$(KO_TCVERSION),$(filter-out $(UNSUPPORTED_ARCHS),$(shell sed -n -e '/TC_ARCH/ s/.*= *//p' ../../toolchain/syno-$(KO_ARCH)-$(KO_TCVERSION)/Makefile 2>/dev/null))), $(filter $(LEGACY_ARCHS),$(AVAILABLE_KERNEL)))
REMOVE_FROM_GENERIC_ARCHS += $(filter-out $(patsubst %-$(KO_TCVERSION),%,$(KERNEL_DEPEND)),$(TC_ARCH))
# A generic arch none of whose sub-archs has a kernel the package supports
ifeq ($(or $(filter 1,$(DEPENDENCY_WALK)),$(filter check,$(MAKECMDGOALS)),$(if $(KO_TCVERSION),,1),$(strip $(KERNEL_DEPEND))),)
$(call precheck_fatal,Arch '$(ARCH)-$(TCVERSION)' is not supported by $(SPK_NAME): none of its sub-archs is)
endif
endif

# end REQUIRE_KERNEL_MODULE
endif

# end REQUIRE_KERNEL
endif

# Out-of-tree drivers: built per kernel here, never by the regular dependency walk
KERNEL_DRIVERS = $(filter driver/%,$(BUILD_DEPENDS) $(DEPENDS))

####

.PHONY: kernel-depend
kernel-depend:
	@bash -e -o pipefail -c ' \
	{ \
	  $(MSG) "kernel-modules archs to be processed: $(KERNEL_DEPEND)" ; \
	  rsync -ah --mkpath work$(ARCH_SUFFIX)/tc_vars* work$(ARCH_SUFFIX)/tc_vars-backup ; \
	  for depend in $(KERNEL_DEPEND); \
	  do \
	    log=build-$${depend}.log ; \
	    if [ -n "$$LOGGING_ENABLED" ] && [ "$$LOGGING_FILE" = "$(CURDIR)/$$log" ]; then log=/dev/null ; fi ; \
	    { \
	      $(MAKE) spkclean ; \
	      $(MSG) "Building kernel-modules for $${depend} ARCH" ; \
	      if ! $(MAKE) LOGGING_ENABLED=1 \
	          WORK_DIR=$(CURDIR)/work$(ARCH_SUFFIX) \
	          REQUIRE_KERNEL_MODULE="$(REQUIRE_KERNEL_MODULE)" \
	          REQUIRE_KERNEL_OPTION="$(REQUIRE_KERNEL_OPTION)" \
	          ARCH=$$(echo $${depend} | cut -f1 -d-) \
	          TCVERSION=$$(echo $${depend} | cut -f2 -d-) \
	          -C ../../kernel/syno-$${depend} ; then \
	        $(MSG) $$(printf "%s MAKELEVEL: %02d, PARALLEL_MAKE: %s, DEPEND: %s, NAME: %s - FAILED\n" \
	          "$$(date +%Y%m%d-%H%M%S)" $(MAKELEVEL) "$(PARALLEL_MAKE)" "$${depend}" "kernel-modules") | tee --append $(STATUS_LOG) ; \
	        exit 1 ; \
	      fi ; \
	      for driver in $(KERNEL_DRIVERS); \
	      do \
	        $(MSG) "Building $${driver} for $${depend} ARCH" ; \
	        if ! $(MAKE) LOGGING_ENABLED=1 \
	            WORK_DIR=$(CURDIR)/work$(ARCH_SUFFIX) \
	            INSTALL_PREFIX=$(INSTALL_PREFIX) \
	            ARCH=$$(echo $${depend} | cut -f1 -d-) \
	            TCVERSION=$$(echo $${depend} | cut -f2 -d-) \
	            -C ../../$${driver} ; then \
	          $(MSG) $$(printf "%s MAKELEVEL: %02d, PARALLEL_MAKE: %s, DEPEND: %s, NAME: %s - FAILED\n" \
	            "$$(date +%Y%m%d-%H%M%S)" $(MAKELEVEL) "$(PARALLEL_MAKE)" "$${depend}" "$${driver}") | tee --append $(STATUS_LOG) ; \
	          exit 1 ; \
	        fi ; \
	      done ; \
	      if [ $(words $(KERNEL_DEPEND)) -gt 1 ]; then \
	        $(MSG) "Removing the kernel and driver sources of $${depend}, its modules installed" ; \
	        rm -rf $(CURDIR)/work$(ARCH_SUFFIX)/linux-$$(echo $${depend} | cut -f1 -d-) ; \
	        find $(CURDIR)/work$(ARCH_SUFFIX) -mindepth 1 -maxdepth 1 -type d -name "*-$${depend}" -exec rm -rf {} + ; \
	      fi ; \
	    } > >(tee --append "$$log") 2>&1 ; \
	  done ; \
	  rsync -ah work$(ARCH_SUFFIX)/tc_vars-backup/tc_vars* work$(ARCH_SUFFIX)/. ; \
	}'

###
