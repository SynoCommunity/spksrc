PKG_NAME = rustdesk-server
PKG_VERS = 1.1.16
PKG_EXT = tar.gz
PKG_DOWNLOAD_METHOD = git
PKG_GIT_HASH = 73523b31cfd25d77dee862e6fc9f5e1fb5e485ef
PKG_GIT_SUBMODULES = libs/hbb_common
PKG_DIST_SITE = https://github.com/rustdesk/rustdesk-server.git
PKG_DIST_FILE = $(PKG_NAME)-git$(PKG_GIT_HASH).$(PKG_EXT)
PKG_DIR = $(PKG_NAME)-git$(PKG_GIT_HASH)

DEPENDS = cross/libsodium

UNSUPPORTED_ARCHS_REASON = ARMv5 ring asm fails; ARMv7L/PPC dependencies unsupported
UNSUPPORTED_ARCHS = $(PPC_ARCHS) $(ARMv7L_ARCHS) $(ARMv5_ARCHS)

HOMEPAGE = https://rustdesk.com/
COMMENT = RustDesk Server - Self-hosted relay and rendezvous server for RustDesk remote desktop
LICENSE = AGPL-3.0

ENV += SODIUM_LIB_DIR=$(STAGING_INSTALL_PREFIX)/lib
ENV += SODIUM_SHARED=1

MIN_RUSTC_VERSION = 1.71

CARGO_BUILD_ARGS = --locked

include ../../mk/spksrc.cross-rust.mk
