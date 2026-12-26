PKG_NAME = dsmagnet
PKG_VERS = 1.1.0
PKG_EXT = tar.gz
PKG_DIST_NAME = v$(PKG_VERS).$(PKG_EXT)
PKG_DIST_SITE = https://github.com/vjt/dsmagnet/archive/refs/tags
PKG_DIST_FILE = $(PKG_NAME)-$(PKG_VERS).$(PKG_EXT)
PKG_DIR = $(PKG_NAME)-$(PKG_VERS)

DEPENDS =

HOMEPAGE = https://github.com/vjt/dsmagnet
COMMENT  = Phone web app for Download Station: add magnet links and URLs, manage the downloads.
LICENSE  = MIT

INSTALL_TARGET = dsmagnet_install

include ../../mk/spksrc.cross-install.mk

.PHONY: dsmagnet_install
dsmagnet_install:
	install -m 755 -d $(STAGING_INSTALL_PREFIX)
	cp -R $(WORK_DIR)/$(PKG_DIR)/ui $(STAGING_INSTALL_PREFIX)/
