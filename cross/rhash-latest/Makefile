PKG_NAME = RHash
PKG_VERS = 1.4.6
PKG_EXT = tar.gz
PKG_DIST_NAME = v$(PKG_VERS).$(PKG_EXT)
PKG_DIST_SITE = https://github.com/rhash/RHash/archive
PKG_DIST_FILE=$(PKG_NAME)-v$(PKG_VERS).$(PKG_EXT)
PKG_DIR = $(PKG_NAME)-$(PKG_VERS)

DEPENDS = cross/openssl3

# blake3 and shani not supported (and other changes)
# gcc 4.3.7 has no C11 anonymous struct/union members, which blake3_ctx uses:
#   librhash/algorithms.c:140: 'blake3_ctx' has no member named 'root'
MIN_GCC_VERSION = 4.6

HOMEPAGE = http://rhash.sf.net/
COMMENT  = RHash (Recursive Hasher) is a console utility for computing and verifying hash sums of files. It supports CRC32, CRC32C, MD4, MD5, SHA1, SHA256, SHA512, SHA3, AICH, ED2K, DC++ TTH, BitTorrent BTIH, Tiger, GOST R 34.11-94, RIPEMD-160, HAS-160, EDON-R, and Whirlpool.
LICENSE  = 0-Clause BSD

include ../../mk/spksrc.common.mk

ifeq ($(findstring $(ARCH),$(ARMv5_ARCHS) $(ARMv7_ARCHS) $(ARMv7L_ARCHS)),$(ARCH))
CONFIGURE_ARGS = --target=arm-linux
endif
ifeq ($(findstring $(ARCH),$(ARMv8_ARCHS)),$(ARCH))
CONFIGURE_ARGS = --target=aarch64-linux
endif
ifeq ($(findstring $(ARCH),$(PPC_ARCHS)),$(ARCH))
CONFIGURE_ARGS = --target=ppc-linux
endif
ifeq ($(findstring $(ARCH),$(i686_ARCHS)),$(ARCH))
CONFIGURE_ARGS = --target=x86-linux
endif
ifeq ($(findstring $(ARCH),$(x64_ARCHS)),$(ARCH))
CONFIGURE_ARGS = --target=x86_64-linux
endif
CONFIGURE_ARGS += --prefix=$(INSTALL_PREFIX) --enable-symlinks --disable-static

# rhash calls aligned_alloc from glibc 2.15 on, which glibc only added in 2.16: under a C11
# compiler (gcc 8.5 on 88f6281, glibc 2.15) take its posix_memalign path instead.
ifeq ($(call version_lt, $(TC_GLIBC), 2.16),1)
RHASH_CFLAGS = -DNO_STDC_ALIGNED_ALLOC
endif

# ENV is ignored, CFLAGS must be passed with --extra-cflags
ifeq ($(call version_lt, $(TC_GCC), 5.0),1)
CONFIGURE_ARGS += --extra-cflags="-std=c99 $(CFLAGS) $(RHASH_CFLAGS)"
else
CONFIGURE_ARGS += --extra-cflags="$(CFLAGS) $(RHASH_CFLAGS)"
endif

# ENV is ignored, LDFLAGS must be passed with --extra-ldflags
CONFIGURE_ARGS += --extra-ldflags="$(LDFLAGS)"

CONFIGURE_ARGS += --enable-openssl

INSTALL_ARGS = install install-lib-headers install-lib-so-link DESTDIR=$(INSTALL_DIR) prefix=$(INSTALL_PREFIX)

include ../../mk/spksrc.cross-cc.mk
