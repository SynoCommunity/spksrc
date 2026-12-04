SPK_NAME = container-manager-widget
SPK_VERS = 0.1.0
SPK_REV = 1
SPK_ICON = src/container-manager-widget.png

# Plain files for the DSM desktop (no service, no program): one package for every CPU
override ARCH = noarch

REQUIRED_MIN_DSM = 7.2

MAINTAINER = @mattcarvercom
MAINTAINER_URL = https://github.com/mattcarvercom
DISPLAY_NAME = Container Manager Widget
DESCRIPTION = A widget for the DSM widget box that shows your containers at a glance: how many run, which ones need attention, and what the busiest ones use. It reads Container Manager and, like it, is for administrators.
HOMEPAGE = https://github.com/mattcarvercom/container-manager-widget-spk
LICENSE = MIT
CHANGELOG = "Initial release."

STARTABLE = no

# DSM desktop widget: no window and no application of its own, only the widget the config registers
DSM_UI_DIR = app
DSM_UI_CONFIG = src/app/config

PRE_COPY_TARGET = container_widget_pre_copy
POST_STRIP_TARGET = container_widget_extra_install

include ../../mk/spksrc.spk.mk

# No sources to build: DSM 7 needs a non-empty target folder
.PHONY: container_widget_pre_copy
container_widget_pre_copy:
	mkdir -p $(STAGING_INSTALL_PREFIX)
	echo "Container Manager Widget" > $(STAGING_INSTALL_PREFIX)/README

.PHONY: container_widget_extra_install
container_widget_extra_install:
	install -m 755 -d $(STAGING_DIR)/app/texts/enu
	install -m 644 src/app/container-widget.js $(STAGING_DIR)/app/
	install -m 644 src/app/texts/enu/strings $(STAGING_DIR)/app/texts/enu/strings
