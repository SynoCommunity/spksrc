PKG_NAME = perestroika
PKG_VERS = 1.0.1
PKG_EXT = tar.gz
PKG_DIST_NAME = v$(PKG_VERS).$(PKG_EXT)
PKG_DIST_SITE = https://github.com/morcatt-labs/perestroika/archive/refs/tags
PKG_DIST_FILE = $(PKG_NAME)-$(PKG_VERS).$(PKG_EXT)
PKG_DIR = $(PKG_NAME)-$(PKG_VERS)

DEPENDS =

HOMEPAGE = https://github.com/morcatt-labs/perestroika
COMMENT  = Writes a docker-compose.yml for each container on the NAS.
LICENSE  = GPLv3

INSTALL_TARGET = perestroika_install

include ../../mk/spksrc.cross-install.mk

.PHONY: perestroika_install
perestroika_install:
	install -m 755 -d $(STAGING_INSTALL_PREFIX)
	cp -R $(WORK_DIR)/$(PKG_DIR)/src/package/lib $(WORK_DIR)/$(PKG_DIR)/src/package/ui $(STAGING_INSTALL_PREFIX)/
	chmod 755 $(STAGING_INSTALL_PREFIX)/ui/api.cgi
