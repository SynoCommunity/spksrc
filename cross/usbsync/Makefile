PKG_NAME = usbsync
PKG_VERS = 1.9.10
PKG_EXT = tar.gz
PKG_DIST_NAME = v$(PKG_VERS).$(PKG_EXT)
PKG_DIST_SITE = https://github.com/alirz1/usbsync/archive
PKG_DIST_FILE = $(PKG_NAME)-$(PKG_VERS).$(PKG_EXT)
PKG_DIR = $(PKG_NAME)-$(PKG_VERS)

HOMEPAGE = https://github.com/alirz1/usbsync
COMMENT  = Sync NAS shared folders to and from USB/eSATA drives with rsync.
LICENSE  = BSD-3-Clause

# The Go module lives in src/ inside the release archive
GO_SRC_DIR = $(WORK_DIR)/$(PKG_DIR)/src
GO_BIN_DIR = $(GO_SRC_DIR)/usbsync

GO_LDFLAGS = -s -w -X main.version=$(PKG_VERS)
GO_BUILD_ARGS = -trimpath

include ../../mk/spksrc.cross-go.mk
