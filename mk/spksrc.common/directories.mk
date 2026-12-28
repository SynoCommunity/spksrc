###############################################################################
# spksrc.common/directories.mk
#
# Work / staging / install / distrib directory layout and install prefixes.
#
# BASEDIR and the helper macros are provided by spksrc.common.mk, which sets
# MKDIR/BASEDIR and loads macros.mk before including this file.
###############################################################################

# * all goes in $(WORK_DIR) : work-arch (for noarch: work-all or work-dsm7), in the current directory
# * it will be installed in $(INSTALL_PREFIX) on the target system (/usr/local/transmission)
# * each source package is unpacked in $(WORK_DIR)
# * the install target installs files in $(WORK_DIR)/install/, known as $(INSTALL_DIR)
#   depending on how the makefiles works, the install prefix may be $(INSTALL_DIR) or
#   $(INSTALL_DIR)/$(INSTALL_PREFIX). This must be assigned to $(STAGING_INSTALL_PREFIX) if needed.
# * the copy target creates a staging area, in $(WORK_DIR)/staging/, known as $(STAGING_DIR).
#   This staging dir does not contain the $(INSTALL_PREFIX)
# * Binaries and libraries are strip in $(STAGING_DIR)
# * The full content of $(STAGING_DIR) is packed, it will then be unpacked on the target in $(INSTALL_PREFIX)

BASE_DISTRIB_DIR  = $(BASEDIR)/distrib
PIP_DISTRIB_DIR = $(abspath $(DISTRIB_DIR)/pip)
PIP_CACHE_DIR = $(WORK_DIR)/pip
TOOLCHAIN_DIR = $(BASE_DISTRIB_DIR)/toolchain
OVERLAY_DIR = $(BASE_DISTRIB_DIR)/overlay
TOOLKIT_DIR = $(BASE_DISTRIB_DIR)/toolkit
KERNEL_DIR = $(BASE_DISTRIB_DIR)/kernel
PACKAGES_DIR = $(BASEDIR)/packages
# Default download location, see spksrc.build/download.mk
ifeq ($(strip $(DISTRIB_DIR)),)
DISTRIB_DIR = $(BASE_DISTRIB_DIR)
endif

ifndef WORK_DIR
WORK_DIR = $(CURDIR)/work$(ARCH_SUFFIX)
endif

# These keep what they make in their own work dir, for others to use later: they log there
# too, whoever asked. Without LOGGING_ENABLED RUNLOG writes that log, and what it shows goes on
# to the log of the build that asked. The rest (cross, python, driver, kernel) builds into the
# asking package's work dir and logs with it.
ifneq ($(filter native overlay toolchain toolkit,$(call tree)),)
ifneq ($(LOG_DIR),$(CURDIR))
LOG_DIR := $(CURDIR)
export LOG_DIR
unexport LOGGING_ENABLED
endif
endif

ifndef LOG_DIR
LOG_DIR = $(CURDIR)
# Exported so that a package build's dependency sub-makes aggregate their logs
# under the invoked package directory. Do NOT export at the repo root: the root
# Makefile only orchestrates (it cd's into each package), so pinning LOG_DIR to
# the root here would send every package's build logs to the repo root instead
# of the package directory (build-<arch>.log, status-build.log, ...).
ifneq ($(CURDIR),$(BASEDIR))
export LOG_DIR
endif
endif

ifndef INSTALL_DIR
INSTALL_DIR = $(WORK_DIR)/install
endif

ifndef INSTALL_PREFIX
ifneq ($(strip $(SPK_NAME)),)
INSTALL_PREFIX = /var/packages/$(SPK_NAME)/target
else
ifneq ($(strip $(PKG_NAME)),)
INSTALL_PREFIX = /usr/local/$(PKG_NAME)
else
INSTALL_PREFIX = /usr/local
endif
endif
endif

ifndef KERNEL_SOURCE_DIR
KERNEL_SOURCE_DIR = $(BASEDIR)/kernel/syno-$(ARCH)-$(TCVERSION)/work/linux
endif

ifeq ($(strip $(STAGING_INSTALL_PREFIX)),)
STAGING_INSTALL_PREFIX = $(INSTALL_DIR)$(INSTALL_PREFIX)
endif

#
# When building spk packages set var directory under
# target/../var to be consequent with the new directory
# structure using localstatedir flag.  But only do so
# when invoking make from under spk/*.  Setting var when
# test-building dependencies from under cross/* is unecessary.
#
ifeq ($(call version_ge, ${TCVERSION}, 7.0),1)
ifeq ($(lastword $(subst /, ,$(INSTALL_PREFIX))),target)
# The sibling 'var' of the install prefix. $(dir) rather than dirname: this is read
# per package and a fork here buys nothing over the string operation.
INSTALL_PREFIX_VAR = $(patsubst %/,%,$(dir $(INSTALL_PREFIX)))/var
endif
endif
ifeq ($(strip $(INSTALL_PREFIX_VAR)),)
INSTALL_PREFIX_VAR  = $(INSTALL_PREFIX)/var
endif
STAGING_INSTALL_PREFIX_VAR  = $(INSTALL_DIR)$(INSTALL_PREFIX_VAR)

ifeq ($(strip $(STAGING_DIR)),)
STAGING_DIR = $(WORK_DIR)/staging
endif

# python wheelhouse directories
ifndef WHEELHOUSE
WHEELHOUSE = $(WORK_DIR)/wheelhouse
endif

ifndef STAGING_INSTALL_WHEELHOUSE
STAGING_INSTALL_WHEELHOUSE = $(STAGING_INSTALL_PREFIX)/share/wheelhouse
endif

# Mandatory directories to access rust based toolchain
CARGO_HOME=$(abspath $(BASE_DISTRIB_DIR)/cargo)
RUSTUP_HOME=$(abspath $(BASE_DISTRIB_DIR)/rustup)
export CARGO_HOME
export RUSTUP_HOME
ifeq ($(findstring cargo,$(subst /,,$(subst :,,$(PATH)))),)
export PATH:=$(abspath $(BASE_DISTRIB_DIR)/cargo/bin):$(PATH)
endif

define create_target_dir
@mkdir -p $$(dirname $@)
endef
