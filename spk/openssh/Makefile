SPK_NAME = openssh
# DSM requires a numeric version: 10.6p2 -> 10.6.2
SPK_VERS = 10.6.2
SPK_REV = 7
SPK_ICON = src/openssh.png

DEPENDS = cross/openssh

include ../../mk/spksrc.common.mk

# DSM 6 runs the service as root through the generic installer. DSM 7 does not
# allow packages to run services as root, which sshd requires: it is started by
# a root Task Scheduler task running share/service-setup.sh instead.
ifeq ($(call version_ge, ${TCVERSION}, 7.0),1)
STARTABLE = no
WIZARDS_DIR = src/wizard/
else
STARTABLE = yes
SERVICE_SETUP = src/service-setup.sh
endif
SPK_COMMANDS = bin/ssh bin/scp bin/ssh-keygen

MAINTAINER = auras
DESCRIPTION = OpenSSH server and client with post-quantum hybrid key exchange (mlkem768x25519-sha256). The server listens on port 22022 by default.
ifeq ($(call version_ge, ${TCVERSION}, 7.0),1)
DESCRIPTION += To change the port, edit "Port" in /var/packages/openssh/var/etc/sshd_config (and the DSM firewall rule), then restart it with /var/packages/openssh/target/share/service-setup.sh stop and start. DSM 7 cannot start it as root itself: create a Task Scheduler triggered task (event Boot-up, user root) that runs: /var/packages/openssh/target/share/service-setup.sh start
else
DESCRIPTION += To change the port, edit "Port" in /var/packages/openssh/target/var/etc/sshd_config (and the DSM firewall rule), then restart the package. The service is started and stopped as root by the package.
endif
DISPLAY_NAME = OpenSSH
CHANGELOG = "Initial release of OpenSSH 10.6p2 with post-quantum key exchange. Add DSM 6 support."
HOMEPAGE = https://www.openssh.com/
LICENSE = BSD-style

FWPORTS = src/${SPK_NAME}.sc

POST_STRIP_TARGET = openssh_extra_install

include ../../mk/spksrc.spk.mk

.PHONY: openssh_extra_install
openssh_extra_install:
	install -m 755 -d $(STAGING_DIR)/share
ifeq ($(call version_ge, ${TCVERSION}, 7.0),1)
	install -m 755 src/service-setup.sh $(STAGING_DIR)/share/service-setup.sh
endif
	install -m 644 src/sshd_config.tpl $(STAGING_DIR)/share/sshd_config.tpl
