PKG_NAME = mergerfs
PKG_VERS = 2.42.0
PKG_EXT = tar.gz
PKG_DIST_NAME = $(PKG_NAME)-$(PKG_VERS).$(PKG_EXT)
PKG_DIST_SITE = https://github.com/trapexit/mergerfs/releases/download/$(PKG_VERS)
PKG_DIR = $(PKG_NAME)-$(PKG_VERS)

MIN_GCC_VERSION = 8
# MS_LAZYTIME (glibc 2.22) and <linux/securebits.h>: an older glibc takes mergerfs 2.40.
MIN_GLIBC_VERSION = 2.22

HOMEPAGE = https://trapexit.github.io/mergerfs/
COMMENT  = mergerfs - a featureful union filesystem.
LICENSE  = ISC

CONFIGURE_TARGET = nop
PRE_COMPILE_TARGET = mergerfs_pre_compile

# needs uppercase PREFIX
INSTALL_ARGS = install DESTDIR=$(INSTALL_DIR) PREFIX=$(INSTALL_PREFIX)

include ../../mk/spksrc.common.mk

ifeq ($(call version_lt,$(TC_GCC),9),1)
ADDITIONAL_LDFLAGS = -lstdc++fs
endif

include ../../mk/spksrc.cross-cc.mk

# when package is not already built:
ifeq ($(wildcard $(COMPILE_COOKIE)),)
# mergerfs comes with its own (statically linked) libfuse, and fails to build
# while using the installed fuse.h (of different version)
ifneq ($(wildcard $(STAGING_INSTALL_PREFIX)/include/fuse.h),)
$(error "mergerfs fails to build when cross/fuse is built before.")
endif
endif

.PHONY: mergerfs_pre_compile
mergerfs_pre_compile:
	@$(MSG) "Create version file"
	@echo "$(PKG_VERS)" > $(WORK_DIR)/$(PKG_DIR)/VERSION 
