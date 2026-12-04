PKG_NAME = mosquitto
PKG_VERS = 2.1.2
PKG_EXT = tar.gz
PKG_DIST_NAME = $(PKG_NAME)-$(PKG_VERS).$(PKG_EXT)
PKG_DIST_SITE = https://mosquitto.org/files/source
PKG_DIR = $(PKG_NAME)-$(PKG_VERS)

DEPENDS  = cross/c-ares
DEPENDS += cross/openssl3
DEPENDS += cross/cjson
DEPENDS += cross/sqlite

# C++17 required by mosquittopp:
#   CMake Error in lib/cpp/CMakeLists.txt: Target "mosquittopp" requires the
#   language dialect "CXX17"
MIN_GCC_VERSION = 7
# TCP_USER_TIMEOUT, which glibc defines from 2.18 on (and kernels from 2.6.37).
MIN_GLIBC_VERSION = 2.18

HOMEPAGE = https://www.mosquitto.org/
COMMENT  = Eclipse Mosquitto is an open source (EPL/EDL licensed) message broker that implements the MQTT protocol versions 5.0, 3.1.1 and 3.1.
LICENSE  = EPL 1.0 and EDL 1.0

CONFIGURE_ARGS += -DWITH_SRV=ON
CONFIGURE_ARGS += -DWITH_DOCS=OFF
CONFIGURE_ARGS += -DWITH_TESTS=OFF
CONFIGURE_ARGS += -DWITH_PLUGIN_EXAMPLES=OFF
CONFIGURE_ARGS += -DWITH_HTTP_API=OFF

include ../../mk/spksrc.cross-cmake.mk
