SPK_NAME = usbsync
SPK_VERS = 1.9.10
SPK_REV = 1
SPK_ICON = src/usbsync.png

DEPENDS = cross/usbsync cross/rsync

MAINTAINER = alirz1
MAINTAINER_URL = https://github.com/alirz1
DESCRIPTION = Sync NAS shared folders to and from USB/eSATA drives with rsync. Create sync jobs, that auto run when usb drive is plugged in, based on usb drive's UUID match. Two-pane picker, dry-run previews, mirroring, saved jobs with schedules, auto-eject, pause/resume and Gmail/Pushbullet notifications. The service runs as the package user, which needs access to the shares and usbshare.
DISPLAY_NAME = USB Sync
CHANGELOG = "Initial package release."
HOMEPAGE = https://github.com/alirz1/usbsync
LICENSE = BSD-3-Clause
LICENSE_FILE = $(WORK_DIR)/$(SPK_NAME)-$(SPK_VERS)/LICENSE

# Web UI: on DSM 7.2 and later DSM's nginx serves it at /usbsync on DSM's own HTTPS port (web-config / app-portal in
# conf/resource) and USB Sync listens on a unix socket only. DSM 7.0/7.1 have no web-config, so there USB Sync serves
# HTTPS itself on port 8765 with a self-signed certificate (see service-setup.sh). Either way no sign-in goes over HTTP.
REQUIRED_MIN_DSM = 7.0

SERVICE_USER = auto
# the package user joins group http (DSM's nginx user) so it can hand the socket directory to that group
SYSTEM_GROUP = http
STARTABLE = yes
SERVICE_SETUP = src/service-setup.sh

DSM_UI_DIR = app
DSM_UI_CONFIG = src/app/config
CONF_DIR = src/conf

POST_STRIP_TARGET += usbsync_extra_install

include ../../mk/spksrc.spk.mk

# DSM renders these into its own HTTPS nginx server (web-config / app-portal in conf/resource)
.PHONY: usbsync_extra_install
usbsync_extra_install:
	install -m 755 -d $(STAGING_DIR)/etc $(STAGING_DIR)/app/texts/enu
	install -m 644 src/etc/usbsync.json src/etc/usbsync.mustache $(STAGING_DIR)/etc/
	install -m 644 src/app/texts/enu/strings $(STAGING_DIR)/app/texts/enu/strings
	install -m 644 src/app/open.html $(STAGING_DIR)/app/open.html
