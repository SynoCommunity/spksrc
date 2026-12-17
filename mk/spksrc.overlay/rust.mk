###############################################################################
# spksrc.overlay/rust.mk
#
# A rust toolchain, as native/rustc-<version> publishes it: the x.py stage2 tree for this
# arch's synology triple, built with the gcc the directory names (_gcc-<version>), linked
# into rustup under the id a package build asks for (spksrc.toolchain/overlay/rustc.mk).
###############################################################################

# Its own release, and named after the rustup id rather than the toolchain.
PKG_DIST_NAME = $(PKG_NAME)-$(RUST_TC_ID)-$(PKG_REV).$(PKG_EXT)
PKG_DIST_SITE = https://github.com/SynoCommunity/spksrc/releases/download/rust/qoriq
EXTRACT_PATH  = $(INSTALL_DIR)/$(INSTALL_PREFIX)

HOMEPAGE = https://www.rust-lang.org/
COMMENT  = A language empowering everyone to build reliable and efficient software.
LICENSE  = Apache-2.0, MIT licenses

# The toolchain id, which must match spksrc.toolchain/overlay/rustc.mk's _RUST_TC_ID: the
# triple is the same arch map a package build reads (env-rust.mk), vendor field
# "synology". The map needs the arch groups, hence included once the framework is.
OVERLAY_LATE_INCLUDES += ../../mk/spksrc.cross/env-rust.mk
RUST_TC_ID = $(PKG_VERS)-$(subst -unknown-,-synology-,$(RUST_TARGET))-$(TC_ARCH)-$(TC_VERS)-gcc$(OVERLAY_RUST_GCC)

# From rustc 1.95, the toolchain's synology JSON target spec loads only with
# -Zunstable-options. Cargo passes it in the target rustflags; bin/rustc-unstable passes it
# for callers that take one executable and add no rustflags (cargo-c's target probe,
# meson's find_program('rustc')). tc_vars uses it wherever it exists.
RUST_UNSTABLE_SHIM = $(INSTALL_DIR)/$(INSTALL_PREFIX)/bin/rustc-unstable

.PHONY: rust-post_install
rust-post_install:
	@$(MSG) "Rust toolchain $(RUST_TC_ID) staged in $(RUSTUP_HOME)/toolchains"
ifeq ($(call version_ge, $(PKG_VERS), 1.95),1)
	@printf '%s\n' '#!/bin/sh' \
	  '# rustc >= 1.95 loads this toolchain'"'"'s JSON target spec only with -Zunstable-options' \
	  'exec "$${0%/*}/rustc" -Zunstable-options "$$@"' > $(RUST_UNSTABLE_SHIM)
	@chmod 755 $(RUST_UNSTABLE_SHIM)
endif
	@export PATH="$(CARGO_HOME)/bin:$${PATH}" ; \
	which rustup ; \
	rustup --version ; \
	rustup toolchain link $(RUST_TC_ID) $(abspath $(INSTALL_DIR)/$(INSTALL_PREFIX)) ; \
	rustup show
