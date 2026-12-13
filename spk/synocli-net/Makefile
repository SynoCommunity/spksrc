SPK_NAME = synocli-net
SPK_VERS = 10.0
SPK_REV = 24
SPK_ICON = src/synocli-net.png

DEPENDS  = cross/tmux
DEPENDS += cross/links
DEPENDS += cross/socat
DEPENDS += cross/rsync
DEPENDS += cross/autossh
DEPENDS += cross/arp-scan
DEPENDS += cross/mtr
DEPENDS += cross/etherwake
DEPENDS += cross/inetutils
DEPENDS += cross/netcat
DEPENDS += cross/imapfilter
DEPENDS += cross/sshfs
DEPENDS += cross/nmap
DEPENDS += cross/screen

include ../../mk/spksrc.common.mk

# Each taken where its own floors admit the arch; descriptions follow spksrc.spk.mk.
$(call depend,cross/bind,nop)
$(call depend,cross/ser2net,nop)
$(call depend,cross/aria2,nop)

OPTIONAL_DESC =

MAINTAINER = ymartin59
DESCRIPTION = "SynoCli Network Tools provides a set of small command-line utilities: screen, tmux, socat, nmap, arp-scan, mtr \(My traceroute\), links, rsync, xxhsum, autossh \(including openssh, sftp and scp\), etherwake, telnet, whois, sshfs, IMAPFilter$(OPTIONAL_DESC)."
DISPLAY_NAME = SynoCli Network Tools
STARTABLE = no

DOCS_URL = "\<a target=\"_blank\" href=\"https://docs.synocommunity.com/packages/synocli-net/\"\>SynoCli Network Tools\</a\>"

CHANGELOG  = "1. OpenSSH commands (ssh, scp, sftp, sshd...) are no longer linked into /usr/local/bin, where they collided with the OpenSSH package. They remain in /var/packages/synocli-net/target/bin and sbin. <br/>"
CHANGELOG += "2. Update tmux to v3.8a, socat to v1.8.1.3, rsync to v3.5.2, imapfilter to v2.8.7, nmap to v7.993, screen to v5.0.3, bind to v9.20.31, ser2net to v4.6.11, gensio to v3.0.5 and openssh to v10.6p2. <br/>"
CHANGELOG += "<br/>For package details and specific licences see $(DOCS_URL)".


HOMEPAGE = https://docs.synocommunity.com/packages/synocli-net/
LICENSE = Each tool is licensed under it\'s respective license.

SPK_COMMANDS  = bin/screen
SPK_COMMANDS += bin/tmux
SPK_COMMANDS += bin/nmap bin/nping bin/ncat
SPK_COMMANDS += bin/arp-scan bin/arp-fingerprint
SPK_COMMANDS += bin/links
SPK_COMMANDS += bin/sshfs
SPK_COMMANDS += bin/socat bin/socat1 bin/procan bin/filan
SPK_COMMANDS += bin/socat-broker.sh bin/socat-chain.sh bin/socat-mux.sh
SPK_COMMANDS += bin/rsync
SPK_COMMANDS += bin/xxh128sum bin/xxh32sum bin/xxh64sum bin/xxhsum
SPK_COMMANDS += bin/autossh
# OpenSSH (ssh, scp, sshd...) is not linked into /usr/local/bin: the OpenSSH package
# provides those commands there.
SPK_COMMANDS += sbin/ser2net bin/gensiot bin/gsh bin/gtlssh bin/gtlssh-keygen
SPK_COMMANDS += sbin/mtr sbin/mtr-packet
SPK_COMMANDS += bin/etherwake
SPK_COMMANDS += bin/telnet bin/whois
SPK_COMMANDS += bin/arpaname bin/delv bin/dig bin/mdig
SPK_COMMANDS += bin/aria2c
SPK_COMMANDS += bin/nc bin/netcat
SPK_COMMANDS += bin/imapfilter

include ../../mk/spksrc.spk.mk

# The optional tools taken above, in the description.
ifneq ($(filter cross/bind,$(DEPENDS)),)
# tools of cross/bind (v9.16, v9.18, v9.20)
OPTIONAL_DESC := $(OPTIONAL_DESC)", arpaname, delv, dig, mdig"
endif

ifneq ($(filter cross/ser2net,$(DEPENDS)),)
OPTIONAL_DESC := $(OPTIONAL_DESC)", ser2net"
endif

ifneq ($(filter cross/aria2,$(DEPENDS)),)
OPTIONAL_DESC := $(OPTIONAL_DESC)", aria2c"
endif
