SPK_NAME = immich
SPK_VERS = 4.0.1
SPK_REV = 14
SPK_ICON = src/immich.png

DEPENDS = cross/immich cross/immich-geodata
SPK_DEPENDS = "Node.js_v26:postgresql>=17.10-4:redis:Perl:python314:ffmpeg8"

REQUIRED_MIN_DSM = 7.2

MAINTAINER = SynoCommunity
DISPLAY_NAME = Immich
DESCRIPTION = Self-hosted photo and video backup solution.
CHANGELOG = "Update Immich to v4.0.1."
HOMEPAGE = https://immich.app
SUPPORTURL = https://docs.synocommunity.com/packages/immich/
LICENSE = AGPL-3.0

STARTABLE = yes
SERVICE_USER = auto
SERVICE_SETUP = src/service-setup.sh

SERVICE_PORT  = 2283
SERVICE_PORT_TITLE = $(DISPLAY_NAME)
ADMIN_PORT = $(SERVICE_PORT)

WIZARDS_DIR = src/wizard
SERVICE_WIZARD_SHARENAME = wizard_media_share

POST_STRIP_TARGET = immich_extra_install

SPK_COMMANDS = bin/immich-admin

# immich-model is a git-only dependency (see machine-learning/uv.lock);
# the wheel is prebuilt here (pinned rev) so no git binary is needed on DSM.
IMMICH_MODEL_REV = 0de5234e6cc35ebc24edf6251e151df784559cb9

include ../../mk/spksrc.spk.mk

.PHONY: immich_extra_install
immich_extra_install:
	@$(MSG) Install service launchers
	install -m 755 -d $(STAGING_DIR)/bin
	install -m 755 src/bin/server-launcher.js $(STAGING_DIR)/bin/
	install -m 755 src/bin/immich-ml-launcher.sh $(STAGING_DIR)/bin/
	install -m 755 src/bin/immich-admin $(STAGING_DIR)/bin/
	@$(MSG) Install runtime config template
	install -m 755 -d $(STAGING_DIR)/etc
	install -m 644 src/etc/immich.conf $(STAGING_DIR)/etc/immich.conf
	@$(MSG) Prebuild immich-model wheel
	install -m 755 -d $(STAGING_DIR)/share/immich/wheelhouse
	pip3 wheel --no-deps --no-cache-dir -w $(STAGING_DIR)/share/immich/wheelhouse \
		"immich-model @ git+https://github.com/immich-app/ml-models.git@$(IMMICH_MODEL_REV)"
