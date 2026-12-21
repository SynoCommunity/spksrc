PKG_NAME = netbox
PKG_VERS = 4.7.7
PKG_EXT = tar.gz
PKG_DIST_NAME = v$(PKG_VERS).$(PKG_EXT)
PKG_DIST_FILE = $(PKG_NAME)-$(PKG_VERS).$(PKG_EXT)
PKG_DIST_SITE = https://github.com/netbox-community/netbox/archive/refs/tags
PKG_DIR = $(PKG_NAME)-$(PKG_VERS)

HOMEPAGE = https://netboxlabs.com/
COMMENT = IP address management and data center infrastructure management
LICENSE = Apache-2.0

INSTALL_TARGET = netbox_install

include ../../mk/spksrc.cross-install.mk

.PHONY: netbox_install
netbox_install:
	install -d $(STAGING_INSTALL_PREFIX)/share/netbox
	cd $(WORK_DIR)/$(PKG_DIR) && cp -R netbox docs mkdocs.yml LICENSE.txt NOTICE $(STAGING_INSTALL_PREFIX)/share/netbox/
