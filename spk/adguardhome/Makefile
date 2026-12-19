SPK_NAME = adguardhome
SPK_VERS = 1.0.2
SPK_REV = 1
SPK_ICON = src/adguardhome.png

DEPENDS = cross/adguardhome
UNSUPPORTED_ARCHS = $(PPC_ARCHS)
SPK_CONFLICT = DNSServer DhcpServer

MAINTAINER = publicarray
DISPLAY_NAME = AdGuardHome
DESCRIPTION = Network-wide ads \& trackers blocking DNS server
HOMEPAGE = https://adguard.com/en/adguard-home/overview.html
LICENSE = GPL-3.0
CHANGELOG = "Initial release with AdGuard Home v1.0.2."

STARTABLE = yes
SERVICE_USER = auto
SERVICE_SETUP = src/service-setup.sh

SERVICE_PORT  = 6053
SERVICE_PORT_TITLE = $(DISPLAY_NAME)
FWPORTS = src/adguardhome.sc

# Admin link for in DSM UI
ADMIN_PORT = $(SERVICE_PORT)

include ../../mk/spksrc.common.mk

ifeq ($(call version_lt, ${TCVERSION}, 7.0),1)
# DSM 6 has no setcap; run the service as root to bind port 53.
CONF_DIR = src/conf_6
else
# AdGuard Home needs CAP_NET_BIND_SERVICE and CAP_NET_RAW to bind DNS on port 53.
# The install guard applies them after the package files are installed, and the
# root boot-up task reapplies them at every boot.
SCHEDULED_TASK_BOOTUP = src/scheduled-task/adguardhome-fix.sh boot
SCHEDULED_TASK_USER = root
SCHEDULED_TASK_DESC = Apply AdGuard Home network capabilities after install and at boot
SCHEDULED_TASK_DESC_FRE = Appliquer les capacités réseau d'AdGuard Home après l'installation et au démarrage

POST_STRIP_TARGET = adguardhome_extra_install
SPK_COMMANDS = bin/adguardhome-fix
endif

include ../../mk/spksrc.spk.mk

.PHONY: adguardhome_extra_install
adguardhome_extra_install:
	@$(MSG) Install adguardhome fix script
	install -m 755 -d $(STAGING_DIR)/bin
	install -m 755 src/bin/adguardhome-fix $(STAGING_DIR)/bin/adguardhome-fix
