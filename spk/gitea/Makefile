SPK_NAME = gitea
SPK_VERS = 29.0.0
SPK_REV = 34
SPK_ICON = src/gitea.png

MAINTAINER = wkobiela
DESCRIPTION  = Gitea is a community managed lightweight code hosting solution written in Go.
DISPLAY_NAME = Gitea
CHANGELOG = "Update to 29.0.0. Move conf.ini to custom/conf/app.ini. Fix HTTPS mirroring on older kernels. Requires Git 2.43.2 or newer. Review outbound access rules and SSH keys. Local imports, repository adoption and Git dumb HTTP are no longer supported."

LICENSE = MIT

DEPENDS = cross/gitea
SPK_DEPENDS = "git>=2.43.2"

SERVICE_USER = auto
SERVICE_SETUP = src/service-setup.sh
STARTABLE = yes
WIZARDS_DIR = src/wizard/
SERVICE_WIZARD_SHARENAME = wizard_shared_folder_name

SERVICE_PORT = 8418
SERVICE_PORT_TITLE = gitea UI (HTTP)
ADMIN_PORT = $(SERVICE_PORT)

POST_STRIP_TARGET = gitea_extra_install

include ../../mk/spksrc.spk.mk

.PHONY: gitea_extra_install
gitea_extra_install:
	@$(MSG) "Install Gitea configuration template"
	@install -m 755 -d $(STAGING_DIR)/share
	@install -m 644 src/app.ini $(STAGING_DIR)/share/app.ini
