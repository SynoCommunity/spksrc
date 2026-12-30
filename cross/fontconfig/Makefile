PKG_NAME = fontconfig
PKG_VERS = 2.19.0
PKG_EXT = tar.xz
PKG_DIST_NAME = $(PKG_NAME)-$(PKG_VERS).$(PKG_EXT)
PKG_DIST_SITE = https://gitlab.freedesktop.org/api/v4/projects/890/packages/generic/fontconfig/$(PKG_VERS)
PKG_DIR = $(PKG_NAME)-$(PKG_VERS)

DEPENDS = cross/libexpat cross/freetype cross/libuuid

HOMEPAGE = https://www.freedesktop.org/wiki/Software/fontconfig/
COMMENT  = Fontconfig is a library for configuring and customizing font access.
LICENSE  = GPLv2

CONFIGURE_ARGS  = -Ddoc=disabled
CONFIGURE_ARGS += -Dtests=disabled
CONFIGURE_ARGS += -Dcache-build=disabled
# Force C99: the upstream c11,c99 default picks -std=c11 even on GCC 4.6 (88f6281).
CONFIGURE_ARGS += -Dc_std=c99

ADDITIONAL_CFLAGS  = -O

include ../../mk/spksrc.cross-meson.mk
