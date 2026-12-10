PKG_NAME = njmule
PKG_VERS = 0.8.0
PKG_EXT = tar.xz
PKG_DIST_NAME = $(PKG_NAME)-$(PKG_VERS)-linux-x64-static.$(PKG_EXT)
PKG_DIST_SITE = https://github.com/njMule/njMule/releases/download/v$(PKG_VERS)
PKG_DIR = $(PKG_NAME)-$(PKG_VERS)-linux-x64-static

DEPENDS =

HOMEPAGE = https://njmule.github.io/njMule/
COMMENT  = Open-source eD2K and Kad 2 file-sharing client written in Rust, compatible with eMule.
LICENSE  = GPLv3

INSTALL_TARGET = njmule_install

include ../../mk/spksrc.common.mk

UNSUPPORTED_ARCHS = $(ARM_ARCHS) $(PPC_ARCHS) $(i686_ARCHS)

include ../../mk/spksrc.cross-install.mk

.PHONY: njmule_install
njmule_install:
	@install -d -m 755 $(STAGING_INSTALL_PREFIX)/bin
	@install -m 755 $(WORK_DIR)/$(PKG_DIR)/njmule $(STAGING_INSTALL_PREFIX)/bin/njmule
	@printf 'kind=spk\n' > $(STAGING_INSTALL_PREFIX)/bin/install.properties
	@chmod 644 $(STAGING_INSTALL_PREFIX)/bin/install.properties
	@install -d -m 755 $(STAGING_INSTALL_PREFIX)/share/doc/njmule
	@install -m 644 $(WORK_DIR)/$(PKG_DIR)/LICENSE $(STAGING_INSTALL_PREFIX)/share/doc/njmule/
	@install -m 644 $(WORK_DIR)/$(PKG_DIR)/NOTICE $(STAGING_INSTALL_PREFIX)/share/doc/njmule/
	@install -m 644 $(WORK_DIR)/$(PKG_DIR)/THIRD-PARTY.txt $(STAGING_INSTALL_PREFIX)/share/doc/njmule/
	@install -m 644 $(WORK_DIR)/$(PKG_DIR)/musl-COPYRIGHT $(STAGING_INSTALL_PREFIX)/share/doc/njmule/
