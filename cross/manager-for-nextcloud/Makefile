PKG_NAME = manager-for-nextcloud
PKG_VERS = 0.6.24
PKG_EXT = tar.gz
PKG_DIST_NAME = v$(PKG_VERS).$(PKG_EXT)
PKG_DIST_SITE = https://github.com/SoulInfernoDE/synology-nextcloud-manager/archive/refs/tags
PKG_DIST_FILE = $(PKG_NAME)-$(PKG_VERS).$(PKG_EXT)
PKG_DIR = synology-nextcloud-manager-$(PKG_VERS)

BUILD_DEPENDS = native/nodejs

# Rust edition 2024
MIN_RUSTC_VERSION = 1.99
UNSUPPORTED_ARCHS = $(PPC_ARCHS) $(ARMv5_ARCHS) $(ARMv7L_ARCHS) $(i686_ARCHS)

HOMEPAGE = https://github.com/SoulInfernoDE/synology-nextcloud-manager
COMMENT  = Sets up, checks and maintains Nextcloud on DSM.
LICENSE  = GPL-3.0

# One crate of the workspace: agent, DSM gateway and helper in one program
RUST_SRC_DIR = $(WORK_DIR)/$(PKG_DIR)/crates/ncm-agent
CARGO_BUILD_ARGS = --locked
# Package name on DSM: folders, account (sc-...) and the task of the wizard
ENV += NCM_PACKAGE=$(PKG_NAME)

POST_INSTALL_TARGET = manager-for-nextcloud_ui

include ../../mk/spksrc.cross-rust.mk

# The web interface (static files) and the DSM application around it
.PHONY: manager-for-nextcloud_ui
manager-for-nextcloud_ui: ENV += PATH=$(realpath $(WORK_DIR)/../../../native/nodejs/work-native/node/bin):$(PATH)
manager-for-nextcloud_ui:
	@$(MSG) "- Build the web interface"
	$(RUN) npm ci --ignore-scripts --no-audit --no-fund
	$(RUN) npm run build
	install -d -m 755 $(STAGING_INSTALL_PREFIX)/ui
	cp -R $(WORK_DIR)/$(PKG_DIR)/ui/app/dist/. $(STAGING_INSTALL_PREFIX)/ui/
	cp -R $(WORK_DIR)/$(PKG_DIR)/packaging/synology/ui/. $(STAGING_INSTALL_PREFIX)/ui/
	chmod 755 $(STAGING_INSTALL_PREFIX)/ui/api.cgi
