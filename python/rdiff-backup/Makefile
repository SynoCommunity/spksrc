PKG_NAME = rdiff-backup
PKG_VERS = 2.2.8
PKG_EXT = tar.gz
PKG_DIST_NAME = v$(PKG_VERS).$(PKG_EXT)
PKG_DIST_SITE = https://github.com/rdiff-backup/rdiff-backup/archive/refs/tags
PKG_DIST_FILE = $(PKG_NAME)-$(PKG_VERS).$(PKG_EXT)
PKG_DIR = $(PKG_NAME)-$(PKG_VERS)

DEPENDS = cross/librsync

HOMEPAGE = https://rdiff-backup.net/
COMMENT  = Reverse differential backup tool, over a network or locally.
LICENSE  = GPLv2

# The GitHub tag archive (2.2.8 is not on PyPI) has no git metadata for setuptools_scm.
ENV += SETUPTOOLS_SCM_PRETEND_VERSION=$(PKG_VERS)

include ../../mk/spksrc.python-wheel.mk
