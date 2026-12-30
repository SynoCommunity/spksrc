SPK_NAME = jackett
SPK_VERS = 0.25.360
SPK_REV = 21
SPK_ICON = src/jackett.png
DSM_UI_DIR = app

OPTIONAL_DEPENDS = cross/jackett cross/jackett-mono cross/curl

MAINTAINER = SynoCommunity
MAINTAINER_URL = https://synocommunity.com/
DESCRIPTION = "Jackett works as a proxy server. It translates queries from apps into tracker-site-specific http queries, parses the html response, then sends results back to the requesting software. Jackett is a single repository of maintained indexer scraping and translation logic - removing the burden from other apps."
CHANGELOG = "1. Update Jackett to 0.25.360. <br/>2. Use Mono on DSM 7.1 and earlier and on 32-bit systems."
DISPLAY_NAME = Jackett
HOMEPAGE = https://github.com/Jackett/Jackett
LICENSE = GPLv2
LICENSE_FILE = $(WORK_DIR)/Jackett/LICENSE
HELPURL = https://github.com/Jackett/Jackett/wiki/Troubleshooting

STARTABLE = yes
# 'auto' reserved value grabs SPK_NAME
SERVICE_USER = auto
SERVICE_SETUP = src/service-setup.sh
# Service configuration
SERVICE_PORT = 9117
SERVICE_PORT_TITLE = Jackett (HTTP)

# Admin link
ADMIN_PORT = $(SERVICE_PORT)

UNSUPPORTED_ARCHS = $(PPC_ARCHS)

include ../../mk/spksrc.common.mk

# The bundled .NET runtime needs glibc 2.27 on x64 and ARM64.
# Keep 32-bit targets on Mono (ARM32 needs glibc 2.34 and has CPU limitations).
ifeq ($(and $(filter $(ARCH),$(64bit_ARCHS)),$(call version_ge,$(TC_GLIBC),2.27)),1)
DEPENDS = cross/jackett
else
DEPENDS = cross/curl cross/jackett-mono
SERVICE_SETUP = src/service-setup-mono.sh
SPK_DEPENDS = "mono>=5.10"
endif

POST_STRIP_TARGET = jackett_extra_install

# use alternate TMPDIR as /tmp might be too small and not accessible on DSM >= 7.1.
# TMPDIR is used for jackett built in backup and update
USE_ALTERNATE_TMPDIR = 1

include ../../mk/spksrc.spk.mk

.PHONY: jackett_extra_install
jackett_extra_install:
	@install -m 755 -d $(STAGING_DIR)/var/.config/Jackett
