###############################################################################
# spksrc.cross-cargo-c.mk
#
# A Rust crate's C API (a shared library, its header and its .pc), built and
# installed by cargo-c: spksrc.cross-rust.mk with `cargo cinstall` as its install
# step. See spksrc.cross/cargo-c.mk for the variables.
###############################################################################

CARGO_C = 1

# Before cross-rust.mk, which otherwise makes `cargo install` the install step
ifeq ($(strip $(INSTALL_TARGET)),)
INSTALL_TARGET = cargo_c_install_target
endif

include ../../mk/spksrc.cross-rust.mk
