PKG_NAME = njmule
PKG_VERS = 0.11.0
PKG_EXT = tar.gz
PKG_DIST_NAME = v$(PKG_VERS).$(PKG_EXT)
PKG_DIST_SITE = https://github.com/njMule/njMule/archive
PKG_DIST_FILE = $(PKG_NAME)-$(PKG_VERS).$(PKG_EXT)
PKG_DIR = njMule-$(PKG_VERS)

BUILD_DEPENDS = native/nodejs
DEPENDS =

HOMEPAGE = https://njmule.github.io/njMule/
COMMENT  = Open-source eD2K and Kad 2 file-sharing client written in Rust, compatible with eMule.
LICENSE  = GPLv3

UNSUPPORTED_ARCHS = $(32bit_ARCHS)
UNSUPPORTED_ARCHS_REASON = njMule targets 64-bit systems only

RUST_SRC_DIR = $(WORK_DIR)/$(PKG_DIR)/njmule-engine
CARGO_BUILD_ARGS = --locked --bin njmule

COMPILE_TARGET = njmule_build_ui
POST_INSTALL_TARGET = njmule_post_install

.NOTPARALLEL:

include ../../mk/spksrc.cross-rust.mk

# PATH must be defined after include of spksrc.cross-rust.mk so WORK_DIR is set.
PATH := $(WORK_DIR)/../../../native/nodejs/work-native/node/bin:$(PATH)

.PHONY: njmule_build_ui
njmule_build_ui:
	@$(MSG) "Building njMule web UI assets"
	@cd $(WORK_DIR)/$(PKG_DIR)/njmule-ui && \
		npm ci --no-audit --no-fund && \
		npm run build && \
		npm run translations && \
		npm run flags && \
		npm run compress

.PHONY: njmule_post_install
njmule_post_install:
	@printf 'kind=spk\n' > $(STAGING_INSTALL_PREFIX)/bin/install.properties
	@chmod 644 $(STAGING_INSTALL_PREFIX)/bin/install.properties
	@install -d -m 755 $(STAGING_INSTALL_PREFIX)/share/doc/njmule
	@install -m 644 $(WORK_DIR)/$(PKG_DIR)/LICENSE $(STAGING_INSTALL_PREFIX)/share/doc/njmule/
	@install -m 644 $(WORK_DIR)/$(PKG_DIR)/NOTICE $(STAGING_INSTALL_PREFIX)/share/doc/njmule/
