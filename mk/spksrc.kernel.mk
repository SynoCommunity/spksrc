###############################################################################
# spksrc.kernel.mk
#
# Provides the complete kernel build logic for spksrc.
#
# This makefile supports two distinct execution modes:
#
# ─────────────────────────────────────────────────────────────────────────────
# 1) Standalone Kernel Mode (Reference Mode)
#    Invoked from: spksrc/kernel
#
#    Purpose:
#      - Download and extract Synology kernel sources
#      - Maintain a reference kernel source tree
#
#    Working directory:
#      work
#
#    Extracted source tree:
#      work/linux
#
#    Characteristics:
#      - No package context
#      - No architecture-specific work directory suffix
#      - Similar conceptual role to toolchain/ or toolkit/
#      - Used primarily as a canonical kernel source reference
#
# ─────────────────────────────────────────────────────────────────────────────
# 2) Package Module Mode (Packaging Mode)
#    Invoked from: spksrc/spk/<package>
#    Requires: REQUIRE_KERNEL_MODULE=1
#
#    Purpose:
#      - Prepare kernel source tree for external module compilation
#      - Build modules as part of SPK package generation
#
#    Working directory:
#      work-<arch>-<tcversion>
#
#    Extracted source tree:
#      work-<arch>-<tcversion>/linux-<arch>-<tcversion>
#
#    Characteristics:
#      - Architecture-specific build
#      - Integrated with cross-compilation environment
#      - Kernel tree is local to the package build
#      - Modules are compiled for packaging into SPK
#
# ─────────────────────────────────────────────────────────────────────────────
#
# Build Pipeline
#
# Stage 1: Toolchain bootstrap (MANDATORY)
#   - Ensures the matching toolchain exists
#   - Generates tc_vars* files in the active WORK_DIR
#
# Stage 2: Kernel build
#   - download → checksum → extract → patch
#   - relocate source tree (kernel_post_extract_target)
#   - kernel_configure
#   - kernel_module (if enabled)
#   - kernel_headers (optional)
#   - install → plist
#
# Stage separation guarantees that:
#   - The toolchain environment is fully materialized before kernel logic runs
#   - tc_vars* files are generated once per WORK_DIR
#   - Toolchain and kernel builds remain strictly separated
#
# Key Variables:
#   KERNEL_NAME               Kernel identifier (syno-<arch>-<version>)
#   KERNEL_VERS               Synology OS version (DSM / SRM)
#   KERNEL_ARCH               Target architecture
#   REQUIRE_KERNEL_MODULE     Enables packaging/module mode
#   KERNEL_ARCH_SUFFIX        Derived arch/version suffix
#   KERNEL_COOKIE             Build completion marker
#   KERNEL_PCI_SLOT           1 when a model of the platform has a PCIe slot for
#                             add-in cards; read by spksrc.driver.mk
#
# Important Behavioral Differences:
#   - PKG_NAME and PKG_DIR vary depending on REQUIRE_KERNEL_MODULE
#   - WORK_DIR differs between standalone and packaging modes
#   - Extracted kernel tree location depends on invocation context
#
# Notes:
#  - The kernel build is idempotent when guarded by cookies.
#  - Logging is centralized via RUNLOG.
#  - cross-env.mk consumes tc_vars* generated during Stage1.
#  - Kernel source relocation is handled by kernel_post_extract_target.
#
# Common include structure:
#
#   spksrc.kernel.mk
#   └── spksrc.kernel/
#
#       Core kernel build logic (directly included by spksrc.kernel.mk):
#       ├── base.mk       : Set default kernel environment variables
#       ├── configure.mk  : Prepare kernel sources & set .config
#       ├── module.mk     : Compile kernel modules for SPK
#       ├── headers.mk    : Install kernel headers to staging/include
#       ├── url.mk        : Kernel download URLs
#       └── versions.mk   : Kernel versions per architecture / DSM
#
#       Framework support (invoked externally by the build framework):
#       ├── depend.mk     : Loop over generic architectures and sub-archs
#       └── required.mk   : Check if kernel/module is required by dependencies
#
###############################################################################

# Configure the included makefiles
# Kernel modules are built with the compiler of the Synology toolchain the kernel
# was built with: no compiler overlay, whatever local.mk or the command line asks
override OVERLAY_GCC := OFF
override OVERLAY_BINUTILS := OFF

NAME          = $(KERNEL_NAME)
URLS          = $(KERNEL_DIST_SITE)/$(KERNEL_DIST_NAME)
COOKIE_PREFIX = $(PKG_NAME)-

ifneq ($(strip $(REQUIRE_KERNEL_MODULE)),)
PKG_NAME      = linux-$(subst syno-,,$(NAME))
PKG_DIR       = $(PKG_NAME)
else
PKG_NAME      = linux
PKG_DIR       = $(PKG_NAME)
endif

# kernel download variables
include ../../mk/spksrc.kernel/url.mk
include ../../mk/spksrc.kernel/versions.mk

ifneq ($(KERNEL_DIST_FILE),)
LOCAL_FILE    = $(KERNEL_DIST_FILE)
# download.mk uses PKG_DIST_FILE
PKG_DIST_FILE = $(KERNEL_DIST_FILE)
else
LOCAL_FILE    = $(KERNEL_DIST_NAME)
endif
DISTRIB_DIR   = $(KERNEL_DIR)/$(KERNEL_VERS)
DIST_FILE     = $(DISTRIB_DIR)/$(LOCAL_FILE)
DIST_EXT      = $(KERNEL_EXT)
EXTRACT_CMD   = $(EXTRACT_CMD.$(KERNEL_EXT)) --skip-old-files --strip-components=$(KERNEL_STRIP) $(KERNEL_PREFIX)

#####

ifneq ($(KERNEL_ARCH),)
KERNEL_ARCH_SUFFIX := -$(KERNEL_ARCH)-$(KERNEL_VERS)
else
KERNEL_ARCH_SUFFIX := -$(ARCH)-$(TCVERSION)
endif

#####

# Common directories

### Include common definitions
include ../../mk/spksrc.common.mk

### Include common rules
include ../../mk/spksrc.rules.mk

# Common kernel variables
include ../../mk/spksrc.kernel/base.mk

# Constants
default: all

#####

# Mark toolchain installation as completed using status cookie
KERNEL_COOKIE = $(WORK_DIR)/.$(COOKIE_PREFIX)kernel_done

KERNEL = syno$(KERNEL_ARCH_SUFFIX)

#####

# Prior to interacting with the kernel files
# move the kernel source tree to its final destination
POST_EXTRACT_TARGET      = kernel_post_extract_target

# By default do not install kernel headers
INSTALL_TARGET           = nop

#####

TC ?= syno$(KERNEL_ARCH_SUFFIX)

#####

include ../../mk/spksrc.cross/env-default.mk

include ../../mk/spksrc.rules/status.mk

include ../../mk/spksrc.build/download.mk

checksum: download
include ../../mk/spksrc.build/checksum.mk

extract: checksum status
include ../../mk/spksrc.build/extract.mk

patch: extract
include ../../mk/spksrc.build/patch.mk

kernel_configure: patch
include ../../mk/spksrc.kernel/configure.mk

kernel_module: kernel_configure
include ../../mk/spksrc.kernel/module.mk

install: kernel_module
include ../../mk/spksrc.kernel/headers.mk

install: kernel_headers
include ../../mk/spksrc.build/install.mk

plist: install
include ../../mk/spksrc.build/plist.mk

# -----------------------------------------------------------------------------
# Stage1: Toolchain (MANDATORY)
#  - First call builds the toolchain (download / extract / patch / build)
#  - Second call generates tc_vars* files in the kernel WORK_DIR
# -----------------------------------------------------------------------------
TCVARS_DONE := $(WORK_DIR)/.stage1-tcvars_done

.PHONY: kernel-stage1
kernel-stage1: $(TCVARS_DONE)

ifneq ($(strip $(TC)),)
$(TCVARS_DONE):
	@$(MAKE) WORK_DIR=$(TC_WORK_DIR) $(FWRD_ARGS) --no-print-directory -C ../../toolchain/$(TC) toolchain
	@$(MAKE) WORK_DIR=$(WORK_DIR) $(FWRD_ARGS) --no-print-directory -C ../../toolchain/$(TC) tcvars
else
$(TCVARS_DONE): ;
endif


# -----------------------------------------------------------------------------
# Stage2: kernel cross build
#  - Executes full build pipeline up to plist generation
# -----------------------------------------------------------------------------
.PHONY: kernel-stage2
kernel-stage2: install plist

# all wraps both stages with logging to ensure:
#  - consistent output formatting
#  - proper error propagation
.PHONY: all
all:
	@mkdir -p $(WORK_DIR)
	$(call RUNLOG,kernel-stage1)
	$(call RUNLOG,kernel-stage2)

####

.PHONY: kernel_post_extract_target
kernel_post_extract_target:
	mv $(WORK_DIR)/$(KERNEL_PREFIX) $(WORK_DIR)/$(PKG_DIR)
