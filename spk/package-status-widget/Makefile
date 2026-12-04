SPK_NAME = package-status-widget
SPK_VERS = 0.1.0
SPK_REV = 1
SPK_ICON = src/package-status-widget.png

# Plain files for the DSM desktop (no service, no program): one package for every CPU
override ARCH = noarch

REQUIRED_MIN_DSM = 7.2

MAINTAINER = @mattcarvercom
MAINTAINER_URL = https://github.com/mattcarvercom
DISPLAY_NAME = Package Status Widget
DESCRIPTION = A widget for the DSM widget box that tells you when a package is stopped, so a stopped Tailscale or backup package does not go unnoticed. It reads Package Center and, like it, is for administrators.
HOMEPAGE = https://github.com/mattcarvercom/package-status-widget-spk
LICENSE = MIT
CHANGELOG = "Initial release."

STARTABLE = no

# DSM desktop widget: no window and no application of its own, only the widget the config registers
DSM_UI_DIR = app
DSM_UI_CONFIG = src/app/config

PRE_COPY_TARGET = package_widget_pre_copy
POST_STRIP_TARGET = package_widget_extra_install

include ../../mk/spksrc.spk.mk

# No sources to build: DSM 7 needs a non-empty target folder
.PHONY: package_widget_pre_copy
package_widget_pre_copy:
	mkdir -p $(STAGING_INSTALL_PREFIX)
	echo "Package Status Widget" > $(STAGING_INSTALL_PREFIX)/README

.PHONY: package_widget_extra_install
package_widget_extra_install:
	install -m 755 -d $(STAGING_DIR)/app/texts/enu
	install -m 644 src/app/package-widget.js $(STAGING_DIR)/app/
	install -m 644 src/app/texts/enu/strings $(STAGING_DIR)/app/texts/enu/strings
