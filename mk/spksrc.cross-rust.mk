###############################################################################
# spksrc.cross-rust.mk
#
# Build rust programs
#
# This makefile extends spksrc.cross-cc.mk with Rust-specific functionality
#
# prerequisites:
# - module does not require kernel (REQUIRE_KERNEL)
#
# remarks:
# - CONFIGURE_TARGET is not supported (used for rust target installation)
# - build and install is done in one step
#
###############################################################################

# Configure the included makefiles
URLS          = $(PKG_DIST_SITE)/$(PKG_DIST_NAME)
NAME          = $(PKG_NAME)
COOKIE_PREFIX = $(PKG_NAME)-
ifneq ($(PKG_DIST_FILE),)
LOCAL_FILE    = $(PKG_DIST_FILE)
else
LOCAL_FILE    = $(PKG_DIST_NAME)
endif
DIST_FILE     = $(DISTRIB_DIR)/$(LOCAL_FILE)
DIST_EXT      = $(PKG_EXT)

ifneq ($(ARCH),)
ARCH_SUFFIX = -$(ARCH)-$(TCVERSION)
ifneq ($(ARCH),noarch)
TC = syno$(ARCH_SUFFIX)
endif
endif


# Common makefiles
include ../../mk/spksrc.common.mk

##### rust specific configurations
# A cargo build: COMPILE_TARGET is nop and INSTALL_TARGET is rust_install_target below,
# so install.mk's make-install arguments do not apply.
ifeq ($(filter none,$(BUILD_SYSTEM)),)
BUILD_SYSTEM += cargo
endif

include ../../mk/spksrc.cross/env-rust.mk

# cargo-c, for a crate's C API (USE_CARGO_C = 1): `cargo cinstall` is then the install step
include ../../mk/spksrc.cross/cargo-c.mk

# configure is used to install rust targets
CONFIGURE_TARGET = nop

ifeq ($(strip $(COMPILE_TARGET)),)
COMPILE_TARGET = nop
endif

ifeq ($(strip $(INSTALL_TARGET)),)
INSTALL_TARGET = $(if $(filter 1,$(USE_CARGO_C)),cargo_c_install_target,rust_install_target)
endif

# Set default RUST_SRC_DIR
ifeq ($(strip $(RUST_SRC_DIR)),)
RUST_SRC_DIR = $(WORK_DIR)/$(PKG_DIR)
endif

# A package may pin its dependency graph with its own src/Cargo.lock: the install step
# (cargo install, cargo cinstall) copies it into the source first.
define RUST_CARGO_LOCK
if [ -f $(CURDIR)/src/Cargo.lock ] ; then \
  $(MSG) "Using $(PKG_NAME)'s own Cargo.lock" ; \
  cp $(CURDIR)/src/Cargo.lock $(RUST_SRC_DIR)/Cargo.lock ; \
fi
endef

# Set the cargo install parameters
CARGO_INSTALL_ARGS += --path $(RUST_SRC_DIR)
CARGO_INSTALL_ARGS += --root $(STAGING_INSTALL_PREFIX)

# Append additional install options if present
ifneq ($(strip $(CARGO_BUILD_ARGS)),)
CARGO_INSTALL_ARGS += $(CARGO_BUILD_ARGS)
endif

###

# Rust specific targets
.PHONY: rust_install_target

# Default build with rust and install with cargo.
#
# Toolchain selection is driven by the RUSTUP_TOOLCHAIN env var tc_vars.rust.mk exports, so a
# package never names a toolchain itself and cannot drift from the one the overlay installed.
# https://rust-lang.github.io/rustup/environment-variables.html
rust_install_target:
ifneq ($(strip $(if $(_OVERLAY_RUSTC_ON),$(filter RUSTFLAGS=%,$(ENV)))),)
	@$(MSG) "*********************************************************************"
	@$(MSG) "*** $(PKG_NAME) sets a global RUSTFLAGS, which overrides the toolchain's"
	@$(MSG) "*** CARGO_TARGET_$(RUST_TARGET_UENV)_RUSTFLAGS -- the overlay link flags"
	@$(MSG) "*** (-latomic, the overlay ld) are being dropped. Use ADDITIONAL_RUSTFLAGS."
	@$(MSG) "*********************************************************************"
endif
	@$(RUST_CARGO_LOCK)
	@echo "  ==> Cargo install rust package $(PKG_NAME) (RUSTUP_TOOLCHAIN selects the toolchain)"
	@$(RUN) rustc -vV
	@$(RUN) echo cargo install $(CARGO_INSTALL_ARGS) --target $(RUST_TARGET)
	$(RUN) cargo install $(CARGO_INSTALL_ARGS) --target $(RUST_TARGET)

###

# Include base cross-cc makefile for common functionality
include ../../mk/spksrc.cross-cc.mk
