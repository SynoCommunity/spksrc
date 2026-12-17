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

# DSM's nginx serves the web UI at /usbsync on DSM's own HTTPS port (web-config / app-portal in conf/resource, a
# resource DSM only accepts since 7.2). USB Sync listens on a unix socket only, so nothing listens on the network.
REQUIRED_MIN_DSM = 7.2

SERVICE_USER = auto
# the package user joins group http (DSM's nginx user) so it can hand the socket directory to that group
SYSTEM_GROUP = http
STARTABLE = yes
SERVICE_SETUP = src/service-setup.sh

# web-config updates nginx config during install/uninstall but does not reload nginx
INSTUNINST_RESTART_SERVICES = nginx.service

DSM_UI_DIR = app
DSM_UI_CONFIG = src/app/config
CONF_DIR = src/conf

POST_STRIP_TARGET = usbsync_extra_install

include ../../mk/spksrc.spk.mk

# DSM renders etc/ into its own HTTPS nginx server (web-config / app-portal in conf/resource)
.PHONY: usbsync_extra_install
usbsync_extra_install:
	install -m 755 -d $(STAGING_DIR)/etc $(STAGING_DIR)/app/texts/enu
	install -m 644 src/etc/usbsync.json src/etc/usbsync.mustache $(STAGING_DIR)/etc/
	install -m 644 src/app/texts/enu/strings $(STAGING_DIR)/app/texts/enu/strings
	install -m 644 src/app/open.html $(STAGING_DIR)/app/open.html
	# login-style images: the preview tile in Control Panel > Login Portal > Applications ({0} is 1x or 2x)
	install -m 755 -d $(STAGING_DIR)/app/images/1x $(STAGING_DIR)/app/images/2x
	install -m 644 src/app/images/1x/* $(STAGING_DIR)/app/images/1x/
	install -m 644 src/app/images/2x/* $(STAGING_DIR)/app/images/2x/
