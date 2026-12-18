SPK_NAME = netdata
SPK_VERS = 2.13.0
SPK_REV = 8
SPK_ICON = src/netdata.png

DEPENDS = cross/netdata

SPK_DEPENDS = "python314"

MAINTAINER = SynoCommunity
DISPLAY_NAME = Netdata
DESCRIPTION = Real-time performance monitoring, done right! Monitor your system with beautiful, interactive dashboards.
CHANGELOG = "Update Netdata to v2.13.0. Enable upstream-default collectors, prefer file capabilities, and fix agent version reporting."

HOMEPAGE = https://www.netdata.cloud
HELPURL = https://docs.synocommunity.com/packages/netdata/
LICENSE = GPLv3

STARTABLE = yes
SERVICE_USER = auto
SERVICE_SETUP = src/service-setup.sh

ADMIN_PORT = 19999
SERVICE_PORT = $(ADMIN_PORT)
SERVICE_PORT_TITLE = Netdata (HTTP)
FWPORTS = src/netdata.sc

# Apply the ownership and least-privilege modes/capabilities the privileged plugins need.
SCHEDULED_TASK_BOOTUP = src/scheduled-task/netdata-fix.sh boot
SCHEDULED_TASK_USER = root
SCHEDULED_TASK_DESC = Apply Netdata root helper permissions at install, upgrade, and boot
SCHEDULED_TASK_DESC_FRE = Appliquer les permissions root des plugins Netdata à l'installation, à la mise à jour et au démarrage

SPK_COMMANDS = bin/netdata-fix bin/pgrep bin/netdatacli bin/netdata-support-bundle
SPK_USR_LOCAL_LINKS = bin:usr/sbin/nd-mcp

POST_STRIP_TARGET = netdata_extra_install

include ../../mk/spksrc.spk.mk

.PHONY: netdata_extra_install
netdata_extra_install:
	@$(MSG) Install netdata fix script
	install -m 755 -d $(STAGING_DIR)/bin
	install -m 755 src/bin/netdata-fix $(STAGING_DIR)/bin/netdata-fix
	@$(MSG) Install netdatacli and support bundle wrappers
	install -m 755 src/bin/netdatacli $(STAGING_DIR)/bin/netdatacli
	install -m 755 src/bin/netdata-support-bundle $(STAGING_DIR)/bin/netdata-support-bundle
	@$(MSG) Install default netdata configuration
	install -m 755 -d $(STAGING_DIR)/var/etc/netdata
	install -m 644 src/var/etc/netdata/netdata.conf $(STAGING_DIR)/var/etc/netdata/
	@$(MSG) Link root favicon to the dashboard favicon if upstream does not ship one
	@if [ ! -e $(STAGING_DIR)/usr/share/netdata/web/favicon.ico ] && [ -f $(STAGING_DIR)/usr/share/netdata/web/v3/favicon.ico ]; then \
		ln -s v3/favicon.ico $(STAGING_DIR)/usr/share/netdata/web/favicon.ico ; \
	fi
	@$(MSG) Remove build-time SNMP trap profile generator from package
	rm -f $(STAGING_DIR)/usr/libexec/netdata/plugins.d/snmp-trap-profile-gen
