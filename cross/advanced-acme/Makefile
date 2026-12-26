PKG_NAME = advanced-acme
PKG_VERS = 0.1.21
PKG_EXT = tar.gz
PKG_DIST_NAME = v$(PKG_VERS).$(PKG_EXT)
PKG_DIST_SITE = https://github.com/SoulInfernoDE/synology-advanced-acme/archive/refs/tags
PKG_DIST_FILE = $(PKG_NAME)-$(PKG_VERS).$(PKG_EXT)
PKG_DIR = synology-advanced-acme-$(PKG_VERS)

DEPENDS = cross/acme.sh

HOMEPAGE = https://github.com/SoulInfernoDE/synology-advanced-acme
COMMENT  = Automatic SSL certificates for DSM (IONOS SSL, Let's Encrypt, ZeroSSL) with acme.sh and DNS validation.
LICENSE  = GPL-3.0

INSTALL_TARGET = advanced-acme_install

include ../../mk/spksrc.cross-install.mk

# Files the program sources at run time. Not installed: the updater for acme.sh
# (acmeupdate.sh, acmeverify.py, acmepatch.sh, share/acme.sh.signers), as acme.sh comes
# from cross/acme.sh, and share/dsm-task.sh, as spk/advanced-acme has the scheduled task.
ADVANCED_ACME_LIBS = all certs common dns dsm dsmtask expert jobs status

.PHONY: advanced-acme_install
advanced-acme_install:
	install -m 755 -d $(addprefix $(STAGING_INSTALL_PREFIX)/,bin lib share tools)
	install -m 755 $(WORK_DIR)/$(PKG_DIR)/src/bin/advanced-acme $(STAGING_INSTALL_PREFIX)/bin/
	install -m 644 $(foreach f,$(ADVANCED_ACME_LIBS),$(WORK_DIR)/$(PKG_DIR)/src/lib/$(f).sh) $(STAGING_INSTALL_PREFIX)/lib/
	cp -R $(WORK_DIR)/$(PKG_DIR)/src/ui $(STAGING_INSTALL_PREFIX)/
	chmod 755 $(STAGING_INSTALL_PREFIX)/ui/api.cgi
	install -m 644 $(WORK_DIR)/$(PKG_DIR)/LICENSE $(WORK_DIR)/$(PKG_DIR)/VERSION $(STAGING_INSTALL_PREFIX)/
	# Codes for DNS plugins with 2-factor authentication, DSM has no oathtool
	install -m 755 src/oathtool $(STAGING_INSTALL_PREFIX)/tools/
	# acme.sh deploy hook that hands certificates over to DSM
	install -m 644 $(WORK_DIR)/$(PKG_DIR)/src/acme-hooks/deploy/advanced_acme_dsm.sh $(STAGING_INSTALL_PREFIX)/acme.sh/deploy/
	# The options of all acme.sh DNS plugins, for the forms and for the variables allowed
	python3 -I $(WORK_DIR)/$(PKG_DIR)/tools/gen-dnsapi.py $(STAGING_INSTALL_PREFIX)/acme.sh/dnsapi \
		$(STAGING_INSTALL_PREFIX)/ui/dnsapi.json $(STAGING_INSTALL_PREFIX)/share/dnsapi.keys
	# DSM serves the files without cache headers: the version makes browsers load new ones
	sed -i -e 's/"\(app\.js\|app\.css\|theme\.js\)"/"\1?v=$(PKG_VERS)"/' $(STAGING_INSTALL_PREFIX)/ui/index.html
