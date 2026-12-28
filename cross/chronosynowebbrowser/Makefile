PKG_NAME = chronosynowebbrowser
PKG_VERS = 1.2.3
PKG_EXT = tar.gz
PKG_DIST_NAME = $(PKG_NAME)-$(PKG_VERS).$(PKG_EXT)
PKG_DIST_SITE = https://github.com/FrenchStratoBoy/ChronoSynoWebBrowser/releases/download/v$(PKG_VERS)
PKG_DIR = $(PKG_NAME)-$(PKG_VERS)

DEPENDS =

HOMEPAGE = https://github.com/FrenchStratoBoy/ChronoSynoWebBrowser
COMMENT = Basic web browser to open the web interfaces of the devices on your local network from your NAS.
LICENSE = MIT

CONFIGURE_TARGET = nop
COMPILE_TARGET = nop
INSTALL_TARGET = chronosynowebbrowser_install

include ../../mk/spksrc.cross-cc.mk

.PHONY: chronosynowebbrowser_install
chronosynowebbrowser_install:
	install -m 755 -d $(STAGING_INSTALL_PREFIX)/app $(STAGING_INSTALL_PREFIX)/bin $(STAGING_INSTALL_PREFIX)/ui
	install -m 755 $(WORK_DIR)/$(PKG_DIR)/app/chronosyno.py $(STAGING_INSTALL_PREFIX)/app/
	install -m 755 $(WORK_DIR)/$(PKG_DIR)/bin/common.sh $(WORK_DIR)/$(PKG_DIR)/bin/set-password.sh $(STAGING_INSTALL_PREFIX)/bin/
	install -m 755 $(WORK_DIR)/$(PKG_DIR)/ui/launch.cgi $(STAGING_INSTALL_PREFIX)/ui/
	install -m 644 $(WORK_DIR)/$(PKG_DIR)/ui/launch.html $(STAGING_INSTALL_PREFIX)/ui/
