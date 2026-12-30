PKG_NAME = libde265
PKG_VERS = 1.0.16
PKG_EXT = tar.gz
PKG_DIST_NAME = $(PKG_NAME)-$(PKG_VERS).$(PKG_EXT)
PKG_DIST_SITE = https://github.com/strukturag/libde265/releases/download/v$(PKG_VERS)
PKG_DIR = $(PKG_NAME)-$(PKG_VERS)

DEPENDS =

# Legacy autotools/C++11 build, selected for toolchains older than GCC 7.5.
# A compiler with support for C++11 language features is required
# (verified: fails on GCC <= 4.6.4, builds green on 4.7.3).
MIN_GCC_VERSION = 4.7

HOMEPAGE = http://www.libde265.org/
COMMENT  = Open h.265 video codec implementation. 
LICENSE  = LGPLv3

GNU_CONFIGURE = 1
CONFIGURE_ARGS  = --disable-static
# Disable build of applications, build library only
CONFIGURE_ARGS += --disable-dec265
CONFIGURE_ARGS += --disable-sherlock265

ADDITIONAL_CPPFLAGS = -O

include ../../mk/spksrc.cross-cc.mk
