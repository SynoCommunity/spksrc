SPK_NAME = sickchill
SPK_VERS = 20261212
SPK_REV = 15
SPK_ICON = src/sickchill.png

PYTHON_PACKAGE = python312

# legacy archs (88f6281, hi3535) have gcc < 4.9 and cannot build the wheel set
MIN_GCC_VERSION = 4.9

WHEELS = src/requirements-crossenv.txt src/requirements-pure.txt

MAINTAINER = miigotu
DESCRIPTION = Automatic Video Library Manager for TV Shows. It watches for new episodes of your favorite shows, and when they are posted it does its magic.
STARTABLE = yes
DISPLAY_NAME = SickChill
CHANGELOG = "1. Update to 2026.12.12. <br/>"
CHANGELOG += "2. Replace Webserver Tornado with Flask."

HOMEPAGE = https://sickchill.github.io/
LICENSE = GPLv3+

SERVICE_USER = auto

SERVICE_SETUP = src/service-setup.sh
SERVICE_PORT = 8081
SERVICE_PORT_TITLE = $(DISPLAY_NAME)

# Admin link for in DSM UI
ADMIN_PORT = $(SERVICE_PORT)

WIZARDS_DIR = src/wizard/

USE_ALTERNATE_TMPDIR = 1

POST_SERVICE_TARGET = sickchill_extra_install

include ../../mk/spksrc.common.mk

# sickchill is not on PyPI (GitHub tags only), build its wheel here
DEPENDS += python/sickchill

# [cryptography]
# develop still depends on cryptography>=43. certgen.py and helpers.py use it
# for the HTTPS certificate (pyOpenSSL is gone). cryptography >= 40 links the
# OpenSSL at OPENSSL_LIB_DIR / OPENSSL_INCLUDE_DIR, which spksrc sets from the
# staged prefix, and cryptography >= 47 requires OpenSSL 3. cross/openssl3
# stays. The lock is 51.0.1; 48.0.1 needs rustc >= 1.83 and older toolchains
# (e.g. qoriq/rust 1.82) stay on 46.0.7. Both satisfy cryptography>=43.
DEPENDS += cross/openssl3
ifeq ($(call version_ge, $(TC_RUSTC), 1.83),1)
WHEELS += cryptography==48.0.1
else
WHEELS += cryptography==46.0.7
endif

# [PyYAML]
DEPENDS += cross/libyaml

# [sqlalchemy]
# 2026.12.12 requires SQLAlchemy>=2.1.9,<3. 2.1.10 builds its C extensions
# with Cython >= 3.3 (see requirements-sqlalchemy-2.1.10.txt). Cython 3.1+
# output does not compile with GCC 4.x, so DSM 6.2.4 ships the supported
# pure-Python wheel of the same version. greenlet is only the asyncio extra;
# sickchill uses a synchronous Session.
ifeq ($(call version_lt, $(TC_GCC), 5.0),1)
ENV += DISABLE_SQLALCHEMY_CEXT=1
endif

# [lxml]
DEPENDS += cross/libxml2
DEPENDS += cross/libxslt
ifeq ($(call version_lt, $(TC_GCC), 5.0),1)
# Cython 3.1 atomics detection chokes GCC 4.x preprocessors; lxml runs
# fine without them (non-atomic fallback).
WHEELS_CFLAGS += [lxml] -std=c11 -DCYTHON_ATOMICS=0
endif

# [msgpack]
ifeq ($(call version_lt, $(TC_GCC), 5.0),1)
WHEELS_CFLAGS += [msgpack] -std=c11
WHEELS += msgpack==1.0.5
else
WHEELS += msgpack==1.2.4
endif

include ../../mk/spksrc.spk-meta.mk

.PHONY: sickchill_extra_install
sickchill_extra_install:
	install -m 755 -d $(STAGING_DIR)/var
	@$(MSG) Substituting PYTHON_PACKAGE in service-setup
	@sed -i 's|@@PYTHON_PACKAGE@@|$(PYTHON_PACKAGE)|g' $(WORK_DIR)/scripts/service-setup
	@$(MSG) Pinning the sickchill wheel built by python/sickchill
	@ver=$$(sed -n 's/^PKG_VERS[[:space:]]*=[[:space:]]*//p' ../../python/sickchill/Makefile) ; \
	wheelhouse=$(STAGING_DIR)/share/wheelhouse ; \
	for req in $${wheelhouse}/requirements-cross.txt $${wheelhouse}/requirements.txt ; do \
	   mkdir -p $${wheelhouse} ; \
	   touch $${req} ; \
	   grep -qx "sickchill==$${ver}" $${req} || echo "sickchill==$${ver}" >> $${req} ; \
	   sort -u -o $${req} $${req} ; \
	done
