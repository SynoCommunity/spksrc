PKG_NAME = librsvg
PKG_VERS = 2.63.4
PKG_EXT = tar.xz
PKG_DIST_NAME = $(PKG_NAME)-$(PKG_VERS).$(PKG_EXT)
PKG_DIST_SITE = https://download.gnome.org/sources/librsvg/$(word 1, $(subst ., ,$(PKG_VERS))).$(word 2, $(subst ., ,$(PKG_VERS)))
PKG_DIR = $(PKG_NAME)-$(PKG_VERS)

DEPENDS = cross/cairo cross/glib cross/pango cross/gdk-pixbuf cross/libxml2

# Cargo.toml says rust-version 1.92.0 and meson.build msrv 1.92.0.
MIN_RUSTC_VERSION = 1.92

HOMEPAGE = https://wiki.gnome.org/Projects/LibRsvg
COMMENT  = A library to render SVG images to Cairo surfaces.
LICENSE  = LGPLv2.1

CONFIGURE_ARGS += -Dintrospection=disabled
CONFIGURE_ARGS += -Dpixbuf-loader=disabled
CONFIGURE_ARGS += -Ddocs=disabled
CONFIGURE_ARGS += -Dvala=disabled
CONFIGURE_ARGS += -Dtests=false
CONFIGURE_ARGS += -Dtriplet=$(RUST_TARGET)

# meson builds the C library with cargo-cbuild
CARGO_C_VERSION = 0.10.10

# common.mk first: the RUST_TARGET arch map evaluates arch groups at parse time,
# before cross-meson.mk runs.
include ../../mk/spksrc.common.mk
include ../../mk/spksrc.cross-meson.mk
