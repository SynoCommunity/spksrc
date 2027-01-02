PKG_NAME = libde265
PKG_VERS = 1.1.3
PKG_EXT = tar.gz
PKG_DIST_NAME = $(PKG_NAME)-$(PKG_VERS).$(PKG_EXT)
PKG_DIST_SITE = https://github.com/strukturag/libde265/releases/download/v$(PKG_VERS)
PKG_DIR = $(PKG_NAME)-$(PKG_VERS)

DEPENDS =

# 1.1.3 uses CMake and requires C++17 (GCC 7.5 or newer).
MIN_GCC_VERSION = 7.5

HOMEPAGE = http://www.libde265.org/
COMMENT  = Open h.265 video codec implementation.
LICENSE  = LGPLv3

CONFIGURE_ARGS  = -DBUILD_SHARED_LIBS=ON
# Build the decoder library only; no command-line tools or encoder.
CONFIGURE_ARGS += -DENABLE_DECODER=OFF
CONFIGURE_ARGS += -DENABLE_ENCODER=OFF
CONFIGURE_ARGS += -DENABLE_SHERLOCK265=OFF
CONFIGURE_ARGS += -DENABLE_SDL=OFF
CONFIGURE_ARGS += -DENABLE_INTERNAL_DEVELOPMENT_TOOLS=OFF

ADDITIONAL_CXXFLAGS = -O

include ../../mk/spksrc.cross-cmake.mk
