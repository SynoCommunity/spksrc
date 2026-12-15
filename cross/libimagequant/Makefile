PKG_NAME = libimagequant
PKG_VERS = 4.4.1
PKG_EXT = tar.gz
PKG_DIST_NAME = $(PKG_VERS).$(PKG_EXT)
PKG_DIST_SITE = https://github.com/ImageOptim/libimagequant/archive
PKG_DIST_FILE = $(PKG_NAME)-$(PKG_VERS).$(PKG_EXT)
PKG_DIR = $(PKG_NAME)-$(PKG_VERS)

DEPENDS =

HOMEPAGE = https://pngquant.org/lib/
COMMENT  = Small, portable C library for high-quality conversion of RGBA images to 8-bit indexed-color (palette) images.
LICENSE  = GPLv3

# Upstream rust-version for libimagequant 4.x
MIN_RUSTC_VERSION = 1.65

# The C API, built and installed by cargo-c
CARGO_C = 1

# src/Cargo.lock pins the graph tested with the legacy Rust toolchains (the framework
# copies it into the source). Regenerate it whenever PKG_VERS changes.

include ../../mk/spksrc.cross-rust.mk
