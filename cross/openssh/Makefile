PKG_NAME = openssh
PKG_VERS = 10.6p2
PKG_EXT = tar.gz
PKG_DIST_NAME = $(PKG_NAME)-$(PKG_VERS).$(PKG_EXT)
PKG_DIST_SITE = https://cdn.openbsd.org/pub/OpenBSD/OpenSSH/portable
PKG_DIR = $(PKG_NAME)-$(PKG_VERS)

DEPENDS = cross/zlib cross/openssl3

HOMEPAGE = https://www.openssh.com/
COMMENT  = Open source version of SSH connectivity tools.
LICENSE  = BSD-style

GNU_CONFIGURE = 1
INSTALL_ARGS = install-nosysconf DESTDIR=$(INSTALL_DIR) prefix=$(INSTALL_PREFIX)
POST_INSTALL_TARGET = openssh_post_install

CONFIGURE_ARGS = --with-privsep-path=$(INSTALL_PREFIX)/var/empty
# DSM has no 'sshd' user; 'nobody' exists on all DSM versions
CONFIGURE_ARGS += --with-privsep-user=nobody
# DSM kernels are built without seccomp (PR_SET_SECCOMP EINVAL) and the rlimit
# sandbox check fails when cross-compiling; privsep still runs as nobody/chroot
CONFIGURE_ARGS += --with-sandbox=no
CONFIGURE_ARGS += --disable-lastlog --disable-strip
CONFIGURE_ARGS += --disable-utmp --disable-utmpx
CONFIGURE_ARGS += --disable-wtmp --disable-wtmpx
# need to disable use of system getentropy for kernels < 3.17
CONFIGURE_ARGS += ac_cv_func_getentropy=no

include ../../mk/spksrc.cross-cc.mk

.PHONY: openssh_post_install
openssh_post_install:
	cd $(STAGING_INSTALL_PREFIX)/bin && ln -sf ssh slogin
	install -m 755 $(WORK_DIR)/$(PKG_DIR)/contrib/ssh-copy-id $(STAGING_INSTALL_PREFIX)/bin/ssh-copy-id
