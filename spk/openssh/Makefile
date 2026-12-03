SPK_NAME = openssh
# DSM requires a numeric version: 10.6p2 -> 10.6.2
SPK_VERS = 10.6.2
SPK_REV = 6
SPK_ICON = src/openssh.png

DEPENDS = cross/openssh

# Service is started by a root Task Scheduler task (see src/sshd-ctl.sh):
# DSM 7 does not allow packages to run services as root, which sshd requires.
REQUIRED_MIN_DSM = 7.0
STARTABLE = no
SPK_COMMANDS = bin/ssh bin/scp bin/ssh-keygen

MAINTAINER = auras
DESCRIPTION = OpenSSH server and client with post-quantum hybrid key exchange (mlkem768x25519-sha256). The server listens on port 22022 by default. To change the port, edit "Port" in /var/packages/openssh/var/etc/sshd_config (and the DSM firewall rule), then restart it with /var/packages/openssh/target/share/sshd-ctl.sh stop and start. DSM 7 cannot start it as root itself: create a Task Scheduler triggered task (event Boot-up, user root) that runs: /var/packages/openssh/target/share/sshd-ctl.sh start
DISPLAY_NAME = OpenSSH
CHANGELOG = "Initial release of OpenSSH 10.6p2 with post-quantum key exchange."
HOMEPAGE = https://www.openssh.com/
LICENSE = BSD-style

FWPORTS = src/${SPK_NAME}.sc
WIZARDS_DIR = src/wizard/

POST_STRIP_TARGET = openssh_extra_install

include ../../mk/spksrc.spk.mk

.PHONY: openssh_extra_install
openssh_extra_install:
	install -m 755 -d $(STAGING_DIR)/share
	install -m 755 src/sshd-ctl.sh $(STAGING_DIR)/share/sshd-ctl.sh
	install -m 644 src/sshd_config.tpl $(STAGING_DIR)/share/sshd_config.tpl
