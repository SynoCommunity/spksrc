PKG_NAME = rclip
PKG_VERS = 5.1.2
PKG_EXT = tar.gz
PKG_DIST_NAME = $(PKG_NAME)-$(PKG_DIST_ARCH)-unknown-linux-gnu.$(PKG_EXT)
PKG_DIST_SITE = https://github.com/yurijmikhalevich/rclip/releases/download/v$(PKG_VERS)
# the release assets carry no version
PKG_DIST_FILE = $(PKG_NAME)-$(PKG_VERS)-$(PKG_DIST_ARCH)-unknown-linux-gnu.$(PKG_EXT)
PKG_DIR = $(PKG_NAME)-$(PKG_DIST_ARCH)-unknown-linux-gnu

include ../../mk/spksrc.common.mk

# use digests with multiple files
PKG_DIST_ARCH_LIST = x86_64 aarch64

ifeq ($(findstring $(ARCH),$(x64_ARCHS)),$(ARCH))
PKG_DIST_ARCH = x86_64
else ifeq ($(findstring $(ARCH),$(ARMv8_ARCHS)),$(ARCH))
PKG_DIST_ARCH = aarch64
endif

ifeq ($(PKG_DIST_ARCH),)
UNSUPPORTED_ARCHS += $(ARCH)
UNSUPPORTED_ARCHS_REASON = no rclip build is published for this arch
endif

HOMEPAGE = https://github.com/yurijmikhalevich/rclip
COMMENT  = Search photos by text or by a similar image, using an AI model that runs locally.
LICENSE  = MIT

INSTALL_TARGET = rclip_install

include ../../mk/spksrc.cross-install.mk

.PHONY: rclip_install
rclip_install:
	@install -d -m 755 $(STAGING_INSTALL_PREFIX)/bin $(STAGING_INSTALL_PREFIX)/share/rclip
	@install -m 755 $(WORK_DIR)/$(PKG_DIR)/rclip $(STAGING_INSTALL_PREFIX)/bin/
	@install -m 644 $(WORK_DIR)/$(PKG_DIR)/LICENSE $(WORK_DIR)/$(PKG_DIR)/THIRD_PARTY_NOTICES.txt $(STAGING_INSTALL_PREFIX)/share/rclip/
