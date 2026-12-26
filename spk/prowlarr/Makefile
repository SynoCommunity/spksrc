SPK_NAME = prowlarr
SPK_VERS = $(shell date +%Y%m%d)
SPK_REV = 15
SPK_ICON = src/prowlarr.png

DEPENDS = cross/prowlarr

# Arch exclusions for dotnet
DOTNET_CORE_ARCHS = 1

# GLIBC >= 2.27 required (.NET 10 runtime floor; DSM 7.2+)
MIN_GLIBC_VERSION = 2.27
REQUIRED_MIN_DSM = 7.2

MAINTAINER = Team Prowlarr
MAINTAINER_URL = https://prowlarr.com/
DESCRIPTION = Prowlarr is an indexer manager/proxy built on the popular arr .net/reactjs base stack to integrate with your various PVR apps. Prowlarr supports management of both Torrent Trackers and Usenet Indexers. It integrates seamlessly with Lidarr, Mylar3, Radarr, Readarr, and Sonarr offering complete management of your indexers with no per app Indexer setup required \(we do it all\).
CHANGELOG = "Update Prowlarr to v3.2.1.5871."
DISPLAY_NAME = Prowlarr
HOMEPAGE = https://prowlarr.com/
LICENSE  = GPLv3
LICENSE_FILE = $(WORK_DIR)/Prowlarr/LICENSE
HELPURL = https://wiki.servarr.com/prowlarr

STARTABLE = yes
SERVICE_USER = auto
SERVICE_SETUP = src/service-setup.sh
SERVICE_PORT = 9696
SERVICE_PORT_TITLE = $(DISPLAY_NAME)

# Admin link for in DSM UI
ADMIN_PORT = $(SERVICE_PORT)

WIZARDS_DIR = src/wizard/

# use alternate TMPDIR as /tmp might be too small and not accessible on DSM >= 7.1.
# TMPDIR is used for prowlarr built in backup and update
USE_ALTERNATE_TMPDIR = 1

POST_STRIP_TARGET += prowlarr_extra_install

include ../../mk/spksrc.spk.mk

PACKAGE_VERSION = $(SPK_NAME_ARCH)-$(SPK_TCVERS)_$(SPK_VERS)-$(SPK_REV)
PACKAGE_AUTHOR = [SynoCommunity](https://synocommunity.com/)

.PHONY: prowlarr_extra_install
prowlarr_extra_install:
	@$(MSG) "Install config.xml, service wrapper and provide package_info."
	@install -m 755 -d $(STAGING_DIR)/var/.config/Prowlarr
	@install -m 644 src/config.xml $(STAGING_DIR)/var/.config/Prowlarr/config.xml
	@install -m 755 -d $(STAGING_DIR)/bin
	@install -m 755 src/prowlarr-service.sh $(STAGING_DIR)/bin/prowlarr-service
	@echo "PackageVersion=$(PACKAGE_VERSION)\nPackageAuthor=$(PACKAGE_AUTHOR)" > $(STAGING_DIR)/share/Prowlarr/package_info
