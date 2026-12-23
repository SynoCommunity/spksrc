PKG_NAME = yaml
PKG_VERS = 0.2.7
PKG_EXT = tar.gz
PKG_DIST_NAME = $(PKG_NAME)-$(PKG_VERS).$(PKG_EXT)
PKG_DIST_SITE = https://github.com/yaml/libyaml/releases/download/$(PKG_VERS)
PKG_DIR = $(PKG_NAME)-$(PKG_VERS)

DEPENDS =

HOMEPAGE = https://pyyaml.org/wiki/LibYAML
COMMENT  = LibYAML is a YAML parser and emitter library.
LICENSE  = MIT

GNU_CONFIGURE = 1
CONFIGURE_ARGS = --disable-static

POST_INSTALL_TARGET = libyaml_post_install

include ../../mk/spksrc.cross-cc.mk

.PHONY: libyaml_post_install
libyaml_post_install:
	ln -sf libyaml-0.so.2.0.11 $(STAGING_INSTALL_PREFIX)/lib/libyaml-0.so
