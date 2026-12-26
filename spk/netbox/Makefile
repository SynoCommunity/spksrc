SPK_NAME = netbox
SPK_VERS = 4.7.7
SPK_REV = 1
SPK_ICON = src/netbox.png

DEPENDS = cross/netbox
SPK_DEPENDS = "python314:postgresql>=17.12-8:redis>=6.0"
REQUIRED_MIN_DSM = 7.2
MIN_GLIBC_VERSION = 2.34

MAINTAINER = sgabenov
DISPLAY_NAME = NetBox
DESCRIPTION = Network infrastructure management, IP address management and data center inventory.
CHANGELOG = "Initial release of NetBox for DSM 7.2 on x86-64."
HOMEPAGE = https://netboxlabs.com/
SUPPORTURL = https://docs.synocommunity.com/packages/netbox/
LICENSE = Apache-2.0

STARTABLE = yes
SERVICE_USER = auto
SERVICE_SETUP = src/service-setup.sh
WIZARDS_DIR = src/wizard
# Port 8000 is assigned to Icecast.
SERVICE_PORT = 8017
SERVICE_PORT_TITLE = NetBox (HTTP)
DSM_UI_DIR = app
DSM_UI_CONFIG = src/app/config

POST_STRIP_TARGET = netbox_extra_install

include ../../mk/spksrc.common.mk
# The pinned binary wheels target CPython 3.14 on Linux x86-64.
UNSUPPORTED_ARCHS_REASON = Bundled CPython wheels require x86-64
UNSUPPORTED_ARCHS = $(filter-out $(x64_ARCHS),$(ALL_ARCHS))

include ../../mk/spksrc.spk.mk

.PHONY: netbox_extra_install
netbox_extra_install:
	install -m 644 src/configuration.py $(STAGING_DIR)/share/netbox/netbox/netbox/
	install -m 644 src/synology_wsgi.py $(STAGING_DIR)/share/netbox/netbox/
	install -m 644 src/bootstrap.py src/service.py $(STAGING_DIR)/share/netbox/
	install -m 644 src/requirements.txt $(STAGING_DIR)/share/netbox/
	pip3 download --disable-pip-version-check --only-binary=:all: --no-deps --require-hashes \
		--python-version 3.14 --implementation cp --abi cp314 \
		--platform manylinux_2_34_x86_64 --platform manylinux_2_28_x86_64 --platform manylinux_2_17_x86_64 \
		-r src/requirements.txt -d $(STAGING_DIR)/share/netbox/wheels
