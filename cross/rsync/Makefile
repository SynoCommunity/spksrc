PKG_NAME = rsync
PKG_VERS = 3.5.2
PKG_EXT = tar.gz
PKG_DIR = $(PKG_NAME)-$(PKG_VERS)
PKG_DIST_SITE = https://github.com/RsyncProject/rsync/releases/download/v$(PKG_VERS)
PKG_DIST_MIRRORS = https://download.samba.org/pub/rsync/src
PKG_DIST_NAME = $(PKG_NAME)-$(PKG_VERS).$(PKG_EXT)

DEPENDS = cross/xxhash cross/openssl3 cross/lz4 cross/zstd

HOMEPAGE = https://rsync.samba.org/
COMMENT = Rsync is a fast and extraordinarily versatile file copying tool. It can copy locally, to/from another host over any remote shell, or to/from a remote rsync daemon. It offers a large number of options that control every aspect of its behavior and permit very flexible specification of the set of files to be copied. It is famous for its delta-transfer algorithm, which reduces the amount of data sent over the network by sending only the differences between the source files and the existing files in the destination. Rsync is widely used for backups and mirroring and as an improved copy command for everyday use. 
LICENSE = GPLv3

GNU_CONFIGURE = 1
# rsync 3.5 enables IDN (libidn2) by default and aborts without idn2.h
CONFIGURE_ARGS = --disable-idn

include ../../mk/spksrc.cross-cc.mk
