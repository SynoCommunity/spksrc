SPK_NAME = file-light
SPK_VERS = 0.1.0
SPK_REV = 1
SPK_ICON = src/file-light.png

# Plain files for the DSM desktop (no service, no program): one package for every CPU
override ARCH = noarch

REQUIRED_MIN_DSM = 7.2

MAINTAINER = @mattcarvercom
MAINTAINER_URL = https://github.com/mattcarvercom
DISPLAY_NAME = File Light
DESCRIPTION = A disk usage map for DSM, in the spirit of Filelight. Rings show which folders take the space; click a folder to zoom in. It reads sizes through File Station, as the account you are signed in with, so it needs no service and no extra permissions.
HOMEPAGE = https://github.com/mattcarvercom/file-light-spk
LICENSE = MIT
CHANGELOG = "Initial release."

STARTABLE = no

# DSM desktop window: static page in an iframe, no service
DSM_UI_DIR = app
DSM_APP_NAME = SYNO.SDS.FileLight.Application
DSM_UI_CONFIG = src/app/config

PRE_COPY_TARGET = file_light_pre_copy
POST_STRIP_TARGET = file_light_extra_install

include ../../mk/spksrc.spk.mk

# No sources to build: DSM 7 needs a non-empty target folder
.PHONY: file_light_pre_copy
file_light_pre_copy:
	mkdir -p $(STAGING_INSTALL_PREFIX)
	echo "File Light" > $(STAGING_INSTALL_PREFIX)/README

.PHONY: file_light_extra_install
file_light_extra_install:
	install -m 755 -d $(STAGING_DIR)/app/texts/enu $(STAGING_DIR)/app/web
	install -m 644 src/app/file-light.js $(STAGING_DIR)/app/
	install -m 644 src/app/texts/enu/strings $(STAGING_DIR)/app/texts/enu/strings
	install -m 644 src/web/index.html src/web/app.js src/web/style.css $(STAGING_DIR)/app/web/
