SPK_NAME = openssh
# DSM requires a numeric version: 10.6p2 -> 10.6.2
SPK_VERS = 10.6.2
SPK_REV = 1
SPK_ICON = src/openssh.png

DEPENDS = cross/openssh

include ../../mk/spksrc.common.mk

# DSM 6 runs the service as root through the generic installer. DSM 7 does not
# allow packages to run services as root, which sshd requires: it is started by
# a root Task Scheduler task running share/service-setup.sh instead.
ifeq ($(call version_ge, ${TCVERSION}, 7.0),1)
STARTABLE = no
WIZARDS_DIR = $(WORK_DIR)/openssh-wizards
else
STARTABLE = yes
SERVICE_SETUP = src/service-setup.sh
endif
SPK_COMMANDS = bin/ssh bin/scp bin/ssh-keygen

# Default sshd port, also set in src/openssh.sc
SSHD_PORT = 22022

MAINTAINER = auras
DESCRIPTION = OpenSSH server and client with post-quantum hybrid key exchange (mlkem768x25519-sha256). The server listens on port $(SSHD_PORT) by default and accepts public keys only, from members of the administrators group. StrictModes is off because DSM home folders are group-writable by default.
ifeq ($(call version_ge, ${TCVERSION}, 7.0),1)
DESCRIPTION += To change the port, edit "Port" in $(INSTALL_PREFIX_VAR)/etc/sshd_config (and the DSM firewall rule), then restart it with $(INSTALL_PREFIX)/share/service-setup.sh stop and start. DSM 7 cannot start it as root itself: create a Task Scheduler triggered task (event Boot-up, user root) that runs: $(INSTALL_PREFIX)/share/service-setup.sh start. That task runs files owned by the package user as root, so only administrators should be able to act as that user. Stop sshd and delete the task before uninstalling.
else
DESCRIPTION += To change the port, edit "Port" in $(INSTALL_PREFIX_VAR)/etc/sshd_config (and the DSM firewall rule), then restart the package. The service is started and stopped as root by the package.
endif
DISPLAY_NAME = OpenSSH
CHANGELOG = "Initial release of OpenSSH 10.6p2 with post-quantum key exchange."
HOMEPAGE = https://www.openssh.com/
LICENSE = BSD-style

FWPORTS = src/${SPK_NAME}.sc

POST_STRIP_TARGET = openssh_extra_install

include ../../mk/spksrc.spk.mk

# Placeholders replaced at build time, so that paths and port follow this Makefile
OPENSSH_SED = sed -e 's|@INSTALL_PREFIX@|$(INSTALL_PREFIX)|g' \
                  -e 's|@INSTALL_PREFIX_VAR@|$(INSTALL_PREFIX_VAR)|g' \
                  -e 's|@PORT@|$(SSHD_PORT)|g'

.PHONY: openssh_extra_install openssh_wizards
openssh_extra_install:
	install -m 755 -d $(STAGING_DIR)/share
ifeq ($(call version_ge, ${TCVERSION}, 7.0),1)
	install -m 755 src/service-setup.sh $(STAGING_DIR)/share/service-setup.sh
endif
	$(OPENSSH_SED) src/sshd_config.tpl > $(STAGING_DIR)/share/sshd_config.tpl
	chmod 644 $(STAGING_DIR)/share/sshd_config.tpl

# Generate the DSM 7 wizards from src/wizard
openssh_wizards:
	@mkdir -p $(WIZARDS_DIR)
	@for f in src/wizard/*; do $(OPENSSH_SED) $$f > $(WIZARDS_DIR)/$$(basename $$f); done

ifeq ($(call version_ge, ${TCVERSION}, 7.0),1)
wizards: openssh_wizards
endif
