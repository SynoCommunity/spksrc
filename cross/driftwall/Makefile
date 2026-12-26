PKG_NAME = driftwall
PKG_VERS = 1.0.0
PKG_EXT = tar.gz
PKG_DIST_NAME = v$(PKG_VERS).$(PKG_EXT)
PKG_DIST_SITE = https://github.com/mkhasson97/driftwall/archive/refs/tags
PKG_DIST_FILE = $(PKG_NAME)-$(PKG_VERS).$(PKG_EXT)
PKG_DIR = $(PKG_NAME)-$(PKG_VERS)

DEPENDS =

HOMEPAGE = https://github.com/mkhasson97/driftwall
COMMENT  = Animated wallpapers for the desktop of Synology DSM 7.
LICENSE  = GPL-3.0-or-later

INSTALL_TARGET = driftwall_install

include ../../mk/spksrc.cross-install.mk

.PHONY: driftwall_install
driftwall_install:
	install -d -m 755 $(STAGING_INSTALL_PREFIX)
	cp -R $(WORK_DIR)/$(PKG_DIR)/package/payload/. $(STAGING_INSTALL_PREFIX)/
	chmod 755 $(STAGING_INSTALL_PREFIX)/ui/api.cgi
