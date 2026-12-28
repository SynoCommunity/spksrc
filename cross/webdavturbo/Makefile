PKG_NAME = webdavturbo
PKG_VERS = 0.2.6
PKG_EXT = tar.gz
PKG_DIST_NAME = v$(PKG_VERS).$(PKG_EXT)
PKG_DIST_SITE = https://github.com/alirz1/webdavturbo/archive
PKG_DIST_FILE = webdavturbo-$(PKG_VERS).$(PKG_EXT)
PKG_DIR = webdavturbo-$(PKG_VERS)

HOMEPAGE = https://github.com/alirz1/webdavturbo
COMMENT  = Fast WebDAV server with whole-tree listings, built for Synology DSM.
LICENSE  = MIT

GO_SRC_DIR = $(WORK_DIR)/$(PKG_DIR)/cmd/webdavturbo
GO_BIN_DIR = $(GO_SRC_DIR)/webdavturbo

# A release tarball has no VCS data to stamp: set the version for `webdavturbo version`.
GO_LDFLAGS = -s -w -X main.version=$(PKG_VERS)
GO_BUILD_ARGS += -trimpath

include ../../mk/spksrc.cross-go.mk
