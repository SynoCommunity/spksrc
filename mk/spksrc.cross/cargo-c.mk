###############################################################################
# spksrc.cross/cargo-c.mk
#
# cargo-c builds a Rust crate's C API: a shared library, its header and its .pc.
# Included by spksrc.cross-rust.mk and spksrc.cross-meson.mk; active with USE_CARGO_C = 1.
# In a rust package, `cargo cinstall` is the install step; a meson build that calls
# cargo-cbuild gets the tool.
#
# Variables:
#  USE_CARGO_C       1 to use cargo-c, built as native/cargo-c (its version lives there)
#  CARGO_C_MANIFEST  rust package: the Cargo.toml to install, relative to RUST_SRC_DIR
#                    (default: the one with a [package.metadata.capi] table)
#  CARGO_C_ARGS      extra `cargo cinstall` arguments
###############################################################################

ifeq ($(strip $(USE_CARGO_C)),1)

BUILD_DEPENDS += native/cargo-c
CARGO_C_PATH = $(BASEDIR)/native/cargo-c/work-native/install/usr/local/bin

# cargo-cbuild and cargo-cinstall come from native/cargo-c; cargo from CARGO_HOME/bin.
ENV += PATH=$(CARGO_C_PATH):$(CARGO_HOME)/bin:$(PATH)
# cargo-c probes the target with a bare `$RUSTC --print cfg --target`, which reads no
# rustflags: where the toolchain has its rustc-unstable shim, RUSTC names it. Deferred:
# tc_vars.rust.mk, which sets TC_RUSTC_SHIM, is read after this file.
ENV += $(if $(TC_RUSTC_SHIM),RUSTC=$(TC_RUSTC_SHIM))

# The manifest is the crate that declares its C API ([package.metadata.capi]), unless
# CARGO_C_MANIFEST names one.
.PHONY: cargo_c_install_target
cargo_c_install_target:
	@m="$(CARGO_C_MANIFEST)" ; \
	if [ -z "$$m" ] ; then \
	  m=$$(cd $(RUST_SRC_DIR) && grep -l '^\[package\.metadata\.capi' $$(find . -maxdepth 3 -name Cargo.toml -not -path './target/*') 2>/dev/null | head -1) ; \
	fi ; \
	m=$${m:-Cargo.toml} ; \
	$(RUST_CARGO_LOCK) ; \
	$(MSG) "Installing $(PKG_NAME) $(PKG_VERS) with cargo-c ($${m#./})" ; \
	cd $(RUST_SRC_DIR) && env $(ENV) cargo cinstall --locked --release --target $(RUST_TARGET) \
	  --manifest-path "$$m" \
	  --prefix=$(INSTALL_PREFIX) \
	  --libdir=$(INSTALL_PREFIX)/lib \
	  --includedir=$(INSTALL_PREFIX)/include \
	  --pkgconfigdir=$(INSTALL_PREFIX)/lib/pkgconfig \
	  --destdir=$(INSTALL_DIR) \
	  $(CARGO_C_ARGS)

endif
