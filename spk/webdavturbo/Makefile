SPK_NAME = webdavturbo
SPK_VERS = 0.2.6
SPK_REV = 1
SPK_ICON = src/webdavturbo.png

DEPENDS = cross/webdavturbo

# 64-bit models on DSM 7.2 and later only
REQUIRED_MIN_DSM = 7.2
UNSUPPORTED_ARCHS = $(32bit_ARCHS)

MAINTAINER = alirz1
DISPLAY_NAME = WebDAV Turbo
DESCRIPTION = WebDAV Turbo is a fast WebDAV server for your Synology NAS. Open, sync and back up your shared folders from phones, computers and apps over WebDAV, with sign-in using your DSM accounts. Whole folder trees load in one request, so large folders open quickly. Works with ownCloud/Nextcloud-style sync apps and rclone. You choose who can read or write each folder, and you can set speed limits and keep a transfer log. Settings are in the WebDAV Turbo app in the DSM main menu.
CHANGELOG = "Fix a crash (fatal error: concurrent map iteration and map write) during many parallel uploads."
HOMEPAGE = https://github.com/alirz1/webdavturbo
HELPURL = https://github.com/alirz1/webdavturbo/issues
LICENSE = MIT
LICENSE_FILE = $(WORK_DIR)/webdavturbo-$(SPK_VERS)/LICENSE

WIZARDS_DIR = src/wizard

STARTABLE = yes
SERVICE_USER = auto
SERVICE_SETUP = src/service-setup.sh
SERVICE_WIZARD_SHARENAME = wizard_share
FWPORTS = src/webdavturbo.sc

# Settings app, served by DSM at /webman/3rdparty/webdavturbo/ (independent of the WebDAV ports)
DSM_UI_CONFIG = src/app/config

SPK_COMMANDS = bin/webdavturbo

POST_STRIP_TARGET = webdavturbo_extra_install

include ../../mk/spksrc.spk.mk

.PHONY: webdavturbo_extra_install
webdavturbo_extra_install:
	@install -d -m 755 $(STAGING_DIR)/share
	@install -m 644 $(WORK_DIR)/webdavturbo-$(SPK_VERS)/webdavturbo.example.yaml $(STAGING_DIR)/share/webdavturbo.example.yaml
	@install -d -m 755 $(STAGING_DIR)/app
	@install -m 755 src/app/index.cgi.sh $(STAGING_DIR)/app/index.cgi
