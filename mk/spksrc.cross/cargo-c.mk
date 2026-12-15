###############################################################################
# spksrc.cross/cargo-c.mk
#
# cargo-c builds a Rust crate's C API: a shared library, its header and its .pc.
# Included by spksrc.cross-rust.mk and spksrc.cross-meson.mk; active with CARGO_C = 1,
# which spksrc.cross-cargo-c.mk sets, and a meson build that calls cargo-cbuild sets
# itself.
#
# Variables:
#  CARGO_C           1 to use cargo-c
#  CARGO_C_VERSION   minimum cargo-c version; an older or missing one is installed
#  CARGO_C_MANIFEST  spksrc.cross-cargo-c.mk: the Cargo.toml to install, relative to
#                    RUST_SRC_DIR (default: the one with a [package.metadata.capi] table)
#  CARGO_C_ARGS      extra `cargo cinstall` arguments
###############################################################################

ifeq ($(strip $(CARGO_C)),1)

CARGO_C_VERSION ?= 0.10.10

# cargo-cbuild and cargo-cinstall land in CARGO_HOME/bin, where cargo and meson look.
ENV += PATH=$(CARGO_HOME)/bin:$(PATH)
# cargo-c probes the target with a bare `$RUSTC --print cfg --target`, which reads no
# rustflags: TC_RUSTC_PROBE is the toolchain's rustc-unstable shim where it has one
# (rustc >= 1.95 and a JSON target, spksrc.overlay/rust.mk), plain rustc elsewhere.
ENV += RUSTC=$(TC_RUSTC_PROBE)

# A host tool, built with the stable toolchain (tc-rust.mk makes an arch's own rustc the
# rustup default) in a clean environment: no cross CC, target RUSTFLAGS or staging
# pkg-config may leak in. Vendored OpenSSL: immune to the host's OpenSSL layout. One
# install at a time, as packages share CARGO_HOME.
.PHONY: cargo_c_tool
cargo_c_tool:
	@mkdir -p $(CARGO_HOME) ; \
	exec 9>$(CARGO_HOME)/.cargo-c.lock ; flock --timeout 900 9 || exit 1 ; \
	have=$$($(CARGO_HOME)/bin/cargo-cinstall --version 2>/dev/null | awk '{print $$2}' | cut -d+ -f1) ; \
	if [ -n "$$have" ] && [ "$$(printf '%s\n' $(CARGO_C_VERSION) "$$have" | sort -V | head -1)" = "$(CARGO_C_VERSION)" ] ; then \
	  exit 0 ; \
	fi ; \
	$(MSG) "Installing cargo-c $(CARGO_C_VERSION) (found: $${have:-none})" ; \
	env -i PATH="$(CARGO_HOME)/bin:/usr/bin:/bin" HOME="$(HOME)" CARGO_HOME="$(CARGO_HOME)" RUSTUP_HOME="$(RUSTUP_HOME)" RUSTUP_TOOLCHAIN=stable \
	  cargo install cargo-c --locked --force --version $(CARGO_C_VERSION) --features vendored-openssl

# Before configure: meson's setup already looks for cargo-cbuild.
configure_msg: cargo_c_tool

# The manifest is the crate that declares its C API ([package.metadata.capi]), unless
# CARGO_C_MANIFEST names one.
.PHONY: cargo_c_install_target
cargo_c_install_target:
	@m="$(CARGO_C_MANIFEST)" ; \
	if [ -z "$$m" ] ; then \
	  m=$$(cd $(RUST_SRC_DIR) && grep -l '^\[package\.metadata\.capi' $$(find . -maxdepth 3 -name Cargo.toml -not -path './target/*') 2>/dev/null | head -1) ; \
	fi ; \
	m=$${m:-Cargo.toml} ; \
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
