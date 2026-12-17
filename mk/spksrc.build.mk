###############################################################################
# spksrc.build.mk
#
# Standard build pipeline shared by the cross- and native-compilation entry
# points (spksrc.cross-cc.mk and spksrc.native-cc.mk). Chains the per-step
# spksrc.build/*.mk files in canonical order, from download through install.
#
# Pipeline order:
#   download -> checksum -> extract -> patch -> configure -> compile -> install -> plist
#
# Prerequisites provided by the including entry point:
#   - depend  (spksrc.rules/dependency.mk)   referenced by the extract step
#   - status  (spksrc.rules/status.mk)   referenced by the extract step
#   - the build environment (spksrc.cross/env-default.mk or
#     spksrc.native/env-default.mk) included before this file
#
# Notes:
#   - the plist stage takes its snapshot before the install and runs right after it;
#     native build-host tools are not packaged, so their cat_PLIST contributes nothing.
###############################################################################

# Out-of-tree build directory support. cmake and meson always build in a
# separate $(BUILD_DIR) (provided by their env files). The autotools / plain
# GNU make path builds in-source by default and opts in to an out-of-tree build
# by setting BUILD_DIR: the make steps then run from it via BUILD_RUN, with the
# configure script invoked from the source tree. Empty BUILD_DIR keeps the
# historical in-source build.
ifneq ($(strip $(BUILD_DIR)),)
BUILD_RUN        = cd $(BUILD_DIR) && env $(ENV)
CONFIGURE_SCRIPT = $(WORK_DIR)/$(PKG_DIR)/configure
else
BUILD_RUN        = $(RUN)
CONFIGURE_SCRIPT = ./configure
endif

include ../../mk/spksrc.build/download.mk

checksum: download
include ../../mk/spksrc.build/checksum.mk

extract: checksum depend status
include ../../mk/spksrc.build/extract.mk

patch: extract
include ../../mk/spksrc.build/patch.mk

configure: patch
include ../../mk/spksrc.build/configure.mk

compile: configure
include ../../mk/spksrc.build/compile.mk

install: compile
include ../../mk/spksrc.build/install.mk

plist: install
include ../../mk/spksrc.build/plist.mk
