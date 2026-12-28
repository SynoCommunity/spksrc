PKG_NAME = postgresql
# WARNING: ensure this version is used as PG_VERSION in cross/postgis
PKG_VERS = 17.12
PKG_EXT = tar.bz2
PKG_DIST_NAME = $(PKG_NAME)-$(PKG_VERS).$(PKG_EXT)
PKG_DIST_SITE = https://ftp.postgresql.org/pub/source/v$(PKG_VERS)
PKG_DIR = $(PKG_NAME)-$(PKG_VERS)

DEPENDS = cross/openssl3
DEPENDS += cross/libxml2
DEPENDS += cross/libxslt
DEPENDS += cross/readline
DEPENDS += cross/libicu
DEPENDS += cross/libuuid

HOMEPAGE = https://www.postgresql.org
COMMENT  = PostgreSQL is a powerful, open source object-relational database system with over 30 years of active development that has earned it a strong reputation for reliability, feature robustness, and performance

LICENSE  = PostgreSQL Licence

GNU_CONFIGURE = 1
CONFIGURE_ARGS = --with-template=linux 
CONFIGURE_ARGS += --with-openssl
CONFIGURE_ARGS += --without-python
# for uuid-ossp extension (required by immich package)
CONFIGURE_ARGS += --with-uuid=e2fs

# PostgreSQL includes its own time zone database, which it requires for date and time operations. 
# This time zone database is in fact compatible with the IANA time zone database provided by many 
# operating systems such as FreeBSD, Linux, and Solaris, so it would be redundant to install it again. 
# When this option is used, the system-supplied time zone database in DIRECTORY is used instead of 
# the one included in the PostgreSQL source distribution. DIRECTORY must be specified as an 
# absolute path. /usr/share/zoneinfo is a likely directory on some operating systems. 
# Note that the installation routine will not detect mismatching or erroneous time zone data. 
# If you use this option, you are advised to run the regression tests to verify that the time 
# zone data you have pointed to works correctly with PostgreSQL.
# 
# This option is mainly aimed at binary package distributors who know their target operating system well. 
# The main advantage of using this option is that the PostgreSQL package won't need to be upgraded whenever 
# any of the many local daylight-saving time rules change. Another advantage is that PostgreSQL can be 
# cross-compiled more straightforwardly if the time zone database files do not need to be built 
# during the installation.
CONFIGURE_ARGS += --with-system-tzdata=/usr/share/zoneinfo

# If you want to invoke the build from another makefile rather than manually,
# you must unset MAKELEVEL or set it to zero.
# see: INSTALL file
ENV += MAKELEVEL=

# Force export-dynamic for backend executable so extensions can resolve symbols
# Cross-compilation configure test assumes 'no' since it can't run test programs
CONFIGURE_ARGS += LDFLAGS_EX_BE="-Wl,--export-dynamic"

CONTRIB_MODULES = unaccent cube earthdistance ltree pg_trgm uuid-ossp
POST_INSTALL_TARGET = postgresql_contrib_install

include ../../mk/spksrc.cross-cc.mk

.PHONY: postgresql_contrib_install
postgresql_contrib_install:
	@$(MSG) "Building contrib modules"
	$(RUN) bash -c 'for m in $(CONTRIB_MODULES); do make PG_CONFIG=$(STAGING_INSTALL_PREFIX)/bin/pg_config -C contrib/$$m all || exit 1; done'
	$(RUN) bash -c 'for m in $(CONTRIB_MODULES); do make PG_CONFIG=$(STAGING_INSTALL_PREFIX)/bin/pg_config -C contrib/$$m DESTDIR= pkglibdir=$(STAGING_INSTALL_PREFIX)/lib datadir=$(STAGING_INSTALL_PREFIX)/share includedir_server=$(STAGING_INSTALL_PREFIX)/include/server install || exit 1; done'
