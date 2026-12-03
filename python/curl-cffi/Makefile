PKG_NAME = curl-cffi
PKG_REAL_NAME = curl_cffi
PKG_VERS = 0.17.0
PKG_EXT = tar.gz
PKG_DIST_NAME = $(PKG_REAL_NAME)-$(PKG_VERS).$(PKG_EXT)
PKG_DIST_FILE = $(PKG_NAME)-$(PKG_VERS).$(PKG_EXT)
PKG_DIST_SITE = https://files.pythonhosted.org/packages/source/c/curl-cffi
PKG_DIR = $(PKG_REAL_NAME)-$(PKG_VERS)

DEPENDS =

HOMEPAGE = https://github.com/lexiforest/curl_cffi
COMMENT  = Python binding to libcurl-impersonate with browser impersonation support.
LICENSE  = MIT

include ../../mk/spksrc.common.mk

UNSUPPORTED_ARCHS = $(ARMv5_ARCHS) $(ARMv7L_ARCHS) $(PPC_ARCHS)
UNSUPPORTED_ARCHS_REASON = no compatible libcurl-impersonate prebuild: none for PowerPC or ARMv5, and hi3535 is soft float
MIN_GLIBC_VERSION = 2.17

# armv7l is upstream's hard-float ARM name for ARMv7_ARCHS;
# ARMv7L_ARCHS (hi3535) is soft-float and excluded above.
ifneq ($(findstring $(ARCH),$(x64_ARCHS)),)
CURL_CFFI_TARGET_MACHINE = x86_64
else ifneq ($(findstring $(ARCH),$(i686_ARCHS)),)
CURL_CFFI_TARGET_MACHINE = i686
else ifneq ($(findstring $(ARCH),$(ARMv7_ARCHS)),)
CURL_CFFI_TARGET_MACHINE = armv7l
else ifneq ($(findstring $(ARCH),$(ARMv8_ARCHS)),)
CURL_CFFI_TARGET_MACHINE = aarch64
endif
ENV += CURL_CFFI_TARGET_MACHINE=$(CURL_CFFI_TARGET_MACHINE)
ENV += CURL_CFFI_TARGET_POINTER_SIZE=$(if $(findstring $(ARCH),$(32bit_ARCHS)),32,64)

include ../../mk/spksrc.python-wheel.mk
