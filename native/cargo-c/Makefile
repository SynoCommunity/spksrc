PKG_NAME = cargo-c
PKG_VERS = 0.10.10
# crates.io publishes it with the cargo it embeds as build metadata: 0.10.10+cargo-0.86.0.
# The published crate, unlike the git tag, carries the Cargo.lock --locked needs.
PKG_CARGO_VERS = 0.86.0
PKG_EXT = tar.gz
PKG_DIST_NAME = download
PKG_DIST_SITE = https://crates.io/api/v1/crates/$(PKG_NAME)/$(PKG_VERS)+cargo-$(PKG_CARGO_VERS)
PKG_DIST_FILE = $(PKG_NAME)-$(PKG_VERS)+cargo-$(PKG_CARGO_VERS).$(PKG_EXT)
PKG_DIR = $(PKG_NAME)-$(PKG_VERS)+cargo-$(PKG_CARGO_VERS)

DEPENDS =

HOMEPAGE = https://github.com/lu-zero/cargo-c
COMMENT  = Build and install C-ABI compatible dynamic and static libraries from Rust crates (cargo cbuild, cinstall).
LICENSE  = MIT

CONFIGURE_TARGET = nop
COMPILE_TARGET = nop
INSTALL_TARGET = cargo_c_install

include ../../mk/spksrc.native-cc.mk

# Built with the stable toolchain in a clean environment: no cross variable may leak in.
# Vendored OpenSSL: immune to the host's OpenSSL layout. The native pre-pass runs before
# any toolchain, so rustup is installed here when missing, under the lock tc-rust.mk takes.
.PHONY: cargo_c_install
cargo_c_install:
	@exec 5> /tmp/tc-rustc.lock ; flock --timeout $(FLOCK_TIMEOUT) --exclusive 5 || exit 1 ; \
	if [ ! -x $(CARGO_HOME)/bin/rustup ] ; then \
	  $(MSG) "Installing rustup (stable)" ; \
	  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | env CARGO_HOME=$(CARGO_HOME) RUSTUP_HOME=$(RUSTUP_HOME) sh -s -- -y -q --no-modify-path --default-toolchain stable || exit 1 ; \
	fi ; \
	env CARGO_HOME=$(CARGO_HOME) RUSTUP_HOME=$(RUSTUP_HOME) $(CARGO_HOME)/bin/rustup -q toolchain install stable --profile minimal
	cd $(WORK_DIR)/$(PKG_DIR) && env -i PATH="$(CARGO_HOME)/bin:/usr/bin:/bin" HOME="$(HOME)" CARGO_HOME="$(CARGO_HOME)" RUSTUP_HOME="$(RUSTUP_HOME)" RUSTUP_TOOLCHAIN=stable \
	  cargo install --path . --locked --root $(STAGING_INSTALL_PREFIX) --features vendored-openssl
