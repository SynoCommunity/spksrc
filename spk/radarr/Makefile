SPK_NAME = radarr
SPK_VERS = $(shell date +%Y%m%d)
SPK_REV = 28
SPK_ICON = src/radarr.png

DEPENDS = cross/radarr

# Arch exclusions for dotnet
DOTNET_CORE_ARCHS = 1

# GLIBC >= 2.27 required (.NET 10 runtime floor; DSM 7.2+)
MIN_GLIBC_VERSION = 2.27
REQUIRED_MIN_DSM = 7.2

MAINTAINER = Team Radarr
MAINTAINER_URL = https://radarr.video/
DESCRIPTION = Radarr is a movie collection manager for Usenet and BitTorrent users. It can monitor multiple RSS feeds for new movies and will interface with clients and indexers to grab, sort, and rename them. It can also be configured to automatically upgrade the quality of existing files in the library when a better quality format becomes available.
CHANGELOG = "Update Radarr to v7.1.2.11103."
DISPLAY_NAME = Radarr
HOMEPAGE = https://radarr.video/
LICENSE = GPLv3
LICENSE_FILE = $(WORK_DIR)/Radarr/LICENSE
HELPURL = https://wiki.servarr.com/Radarr

STARTABLE = yes
SERVICE_USER = auto
SERVICE_SETUP = src/service-setup.sh
SERVICE_PORT = 8310
SERVICE_PORT_TITLE = $(DISPLAY_NAME)

# Admin link for in DSM UI
ADMIN_PORT = $(SERVICE_PORT)

WIZARDS_DIR = src/wizard/

# use alternate TMPDIR as /tmp might be too small and not accessible on DSM >= 7.1.
# TMPDIR is used for radarr built in backup and update
USE_ALTERNATE_TMPDIR = 1

POST_STRIP_TARGET += radarr_extra_install

include ../../mk/spksrc.spk.mk

PACKAGE_VERSION = $(SPK_NAME_ARCH)-$(SPK_TCVERS)_$(SPK_VERS)-$(SPK_REV)
PACKAGE_AUTHOR = [SynoCommunity](https://synocommunity.com/)

.PHONY: radarr_extra_install
radarr_extra_install:
	@$(MSG) "Install config.xml, service wrapper and provide package_info."
	@install -m 755 -d $(STAGING_DIR)/var/.config/Radarr
	@install -m 644 src/config.xml $(STAGING_DIR)/var/.config/Radarr/config.xml
	@install -m 755 -d $(STAGING_DIR)/bin
	@install -m 755 src/radarr-service.sh $(STAGING_DIR)/bin/radarr-service
	@echo "PackageVersion=$(PACKAGE_VERSION)\nPackageAuthor=$(PACKAGE_AUTHOR)" > $(STAGING_DIR)/share/Radarr/package_info
