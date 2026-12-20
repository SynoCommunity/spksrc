SPK_NAME = rdiff-backup
SPK_VERS = 2.2.8
SPK_REV = 9
SPK_ICON = src/rdiff-backup.png

PYTHON_PACKAGE = python314

WHEELS = src/requirements-crossenv.txt src/requirements-pure.txt

include ../../mk/spksrc.common.mk

# [psutil]
ifeq ($(call version_lt,$(TC_GCC),5.0),1)
WHEELS_CFLAGS += [psutil] -std=gnu99
endif

DEPENDS = cross/librsync cross/attr cross/acl

# [PyYAML]
DEPENDS += cross/libyaml

# [rdiff-backup]
#   - To be built last
DEPENDS += python/rdiff-backup

MAINTAINER = SynoCommunity
DESCRIPTION = Reverse differential backup tool, over a network or locally.
STARTABLE = no
DISPLAY_NAME = rdiff-backup
CHANGELOG = "1. Update to v2.2.8."

HOMEPAGE = https://rdiff-backup.net/
LICENSE  = GPLv2

SERVICE_USER = auto
SERVICE_SETUP = src/service-setup.sh
POST_SERVICE_TARGET = rdiff-backup_extra_install

# https://github.com/SynoCommunity/spksrc/issues/4427
USE_ALTERNATE_TMPDIR = 1

SPK_USR_LOCAL_LINKS = bin:env/bin/rdiff-backup bin:env/bin/rdiff-backup-delete bin:env/bin/rdiff-backup-statistics

include ../../mk/spksrc.spk-meta.mk

.PHONY: rdiff-backup_extra_install
rdiff-backup_extra_install:
	@$(MSG) Substituting PYTHON_PACKAGE in service-setup
	@sed -i 's|@@PYTHON_PACKAGE@@|$(PYTHON_PACKAGE)|g' $(WORK_DIR)/scripts/service-setup
