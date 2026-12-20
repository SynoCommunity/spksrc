PKG_NAME = homegallery
PKG_VERS = 0.1.1
PKG_EXT = tar.gz
PKG_DIST_NAME = v$(PKG_VERS).$(PKG_EXT)
PKG_DIST_SITE = https://github.com/itdove/home-gallery/archive/refs/tags
PKG_DIST_FILE = $(PKG_NAME)-$(PKG_VERS).$(PKG_EXT)
PKG_DIR = home-gallery-$(PKG_VERS)

HOMEPAGE = https://github.com/itdove/home-gallery
COMMENT = Home Gallery application source for SynoCommunity.
LICENSE = Apache-2.0

INSTALL_TARGET = homegallery_install

include ../../mk/spksrc.cross-install.mk

.PHONY: homegallery_install
homegallery_install:
	@install -m 755 -d $(STAGING_INSTALL_PREFIX)/share/$(PKG_NAME)
	@install -m 644 $(WORK_DIR)/$(PKG_DIR)/app.py $(STAGING_INSTALL_PREFIX)/share/$(PKG_NAME)/app.py
	@install -m 644 $(WORK_DIR)/$(PKG_DIR)/LICENSE $(STAGING_INSTALL_PREFIX)/share/$(PKG_NAME)/LICENSE
	@cp -a $(WORK_DIR)/$(PKG_DIR)/static $(STAGING_INSTALL_PREFIX)/share/$(PKG_NAME)/static
