SPK_NAME = homegallery
SPK_VERS = 0.1.2
SPK_REV = 2
SPK_ICON = src/homegallery.png

PYTHON_PACKAGE = python314
WHEELS = src/requirements-pure.txt src/requirements-crossenv.txt
WHEELS_OFFLINE = 1

DEPENDS = cross/homegallery

# The first SynoCommunity recipe targets the x64 family. Expand only after
# building and testing the Python wheel set on each additional architecture.
UNSUPPORTED_ARCHS = $(ARM_ARCHS) $(PPC_ARCHS) $(i686_ARCHS)

REQUIRED_MIN_DSM = 7.1

MAINTAINER = ITDoVe
MAINTAINER_URL = https://github.com/itdove
override DISABLE_GITHUB_MAINTAINER = 1
DESCRIPTION = Tablet-friendly photo gallery dashboard for Synology Photos albums and File Station directories, with slideshow, weather, and news links. Convenience application, not a security product or backup solution; maintain current NAS backups.
DISPLAY_NAME = Home Gallery
CHANGELOG = "Home Gallery 0.1.2-2: clarify package description and supported features."
HOMEPAGE = https://github.com/itdove/home-gallery
LICENSE = Apache-2.0

STARTABLE = yes
SERVICE_USER = auto
SERVICE_SETUP = src/service-setup.sh

ADMIN_PORT = 3081
ADMIN_PROTOCOL = http
ADMIN_URL = /

DSM_UI_DIR = app
DSM_UI_CONFIG = src/app/config
CONF_DIR = src/conf
WIZARDS_DIR = src/wizard

USE_ALTERNATE_TMPDIR = 1
POST_SERVICE_TARGET = homegallery_extra_install

include ../../mk/spksrc.spk-meta.mk

.PHONY: homegallery_extra_install
homegallery_extra_install:
	@$(MSG) Substituting PYTHON_PACKAGE in service-setup
	@sed -i 's|@@PYTHON_PACKAGE@@|$(PYTHON_PACKAGE)|g' $(WORK_DIR)/scripts/service-setup
