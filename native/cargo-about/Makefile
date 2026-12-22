PKG_NAME = cargo-about
PKG_VERS = 0.9.3
PKG_EXT = tar.gz
PKG_DIST_NAME = $(PKG_NAME)-$(PKG_VERS).crate
PKG_DIST_SITE = https://static.crates.io/crates/$(PKG_NAME)
PKG_DIST_FILE = $(PKG_NAME)-$(PKG_VERS).$(PKG_EXT)
PKG_DIR = $(PKG_NAME)-$(PKG_VERS)

DEPENDS =

HOMEPAGE = https://github.com/EmbarkStudios/cargo-about
COMMENT  = Generate a listing of the licenses of a Rust crate's dependencies.
LICENSE  = MIT/Apache-2.0

CONFIGURE_TARGET = nop
COMPILE_TARGET = nop
INSTALL_TARGET = cargo_about_install

include ../../mk/spksrc.native-cc.mk

# Built like native/cargo-c: with the stable toolchain in a clean environment, and with
# rustup installed here when missing, under the lock tc-rust.mk takes.
.PHONY: cargo_about_install
cargo_about_install:
	@exec 5> /tmp/tc-rustc.lock ; flock --timeout $(FLOCK_TIMEOUT) --exclusive 5 || exit 1 ; \
	if [ ! -x $(CARGO_HOME)/bin/rustup ] ; then \
	  $(MSG) "Installing rustup (stable)" ; \
	  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | env CARGO_HOME=$(CARGO_HOME) RUSTUP_HOME=$(RUSTUP_HOME) sh -s -- -y -q --no-modify-path --default-toolchain stable || exit 1 ; \
	fi ; \
	env CARGO_HOME=$(CARGO_HOME) RUSTUP_HOME=$(RUSTUP_HOME) $(CARGO_HOME)/bin/rustup -q toolchain install stable --profile minimal
	cd $(WORK_DIR)/$(PKG_DIR) && env -i PATH="$(CARGO_HOME)/bin:/usr/bin:/bin" HOME="$(HOME)" CARGO_HOME="$(CARGO_HOME)" RUSTUP_HOME="$(RUSTUP_HOME)" RUSTUP_TOOLCHAIN=stable \
	  cargo install --path . --locked --root $(STAGING_INSTALL_PREFIX) --features cli
