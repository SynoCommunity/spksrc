###############################################################################
# spksrc.python-crossenv.mk
#
# Creates a crossenv for cross-compiling wheels.
#   Uses "default" as fallback and create a symlink
#   between $(WORK_DIR)/crossenv -> crossenv-default.
#   Otherwise uses wheel <name>-<version>, then
#   fallback to wheel <name> only.
#   It also generates a crossenv specific python-cc.mk
#   located under $(WORK_DIR)/crossenv-<wheel>/build.
#
###############################################################################

# Targets are executed in the following order:
#  crossenv_msg_target
#  pre_crossenv_target   (override with PRE_CROSSENV_TARGET)
#  build_crossenv_target (override with CROSSENV_TARGET)
#  post_crossenv_target  (override with POST_CROSSENV_TARGET)
# Variables:
#  WHEEL_NAME              Name of wheel to process
#  WHEEL_VERSION           Version of wheel to process (can be empty)

# Defined using PYTHON_PACKAGE_WORK_DIR from spksrc.python.mk or use local work directory
PYTHON_WORK_DIR = $(or $(wildcard $(PYTHON_PACKAGE_WORK_DIR)),$(wildcard $(PYTHON_PACKAGE_DIR)/work-$(ARCH)-$(TCVERSION)),$(WORK_DIR))

# Other Python spk/python* related variables
PYTHON_PKG_VERS             = $(or $(lastword $(subst -, ,$(notdir $(patsubst %/,%,$(wildcard $(PYTHON_WORK_DIR)/Python-[0-9]*))))),$(SPK_VERS))
PYTHON_PKG_VERS_MAJOR_MINOR = $(or $(word 1,$(subst ., ,$(PYTHON_PKG_VERS))).$(word 2,$(subst ., ,$(PYTHON_PKG_VERS))),$(SPK_VERS_MAJOR_MINOR))
PYTHON_PKG_NAME             = python$(subst .,,$(PYTHON_PKG_VERS_MAJOR_MINOR))
PYTHON_PKG_DIR              = Python-$(PYTHON_PKG_VERS)
#
# Named once: PYTHON_LIB_NATIVE reaches the environment through the exported
# PYTHONPATH below, so a $(shell) left here would run uname per spawned process.
HOST_ARCH                  := $(shell uname -m)
HOSTPYTHON_LIB_NATIVE       = $(BASEDIR)/native/$(PYTHON_PKG_NAME)/work-native/$(PYTHON_PKG_DIR)/build/lib.linux-$(HOST_ARCH)-$(PYTHON_PKG_VERS_MAJOR_MINOR)
PYTHON_NATIVE_PATH          = $(BASEDIR)/native/$(PYTHON_PKG_NAME)/work-native/install/usr/local/bin
PYTHON_NATIVE               = $(PYTHON_NATIVE_PATH)/python3
PYTHON_LIB_NATIVE           = $(abspath $(PYTHON_WORK_DIR)/$(PYTHON_PKG_DIR)/build/lib.linux-$(HOST_ARCH)-$(PYTHON_PKG_VERS_MAJOR_MINOR))
PYTHON_LIB_CROSS            = $(abspath $(PYTHON_WORK_DIR)/$(PYTHON_PKG_DIR)/build/lib.linux-$(shell expr "$(TC_TARGET)" : '\([^-]*\)' )-$(PYTHON_PKG_VERS_MAJOR_MINOR))

# wheel crossenv definitions:
# *** Not to be confused with dynamically-created crossenv for building wheels ***
#   Use PYTHON_PACKAGE_DIR from spksrc.spk-meta/python.mk
#   OR use local to current package build crossenv definition directory.
CROSSENV_CONFIG_PATH = $(realpath $(or $(PYTHON_PACKAGE_DIR),$(WORK_DIR)/..)/crossenv)
CROSSENV_COMMON_PATH = $(BASEDIR)/python/crossenv

# A requirement definition is a combined legacy file or a set of standard
# requirement files sharing one base name: .txt (bootstrap), -build.txt,
# -cross.txt and -wheelhouse.txt.
_crossenv_req_set = $(wildcard $(1).txt $(1)-build.txt $(1)-cross.txt $(1)-wheelhouse.txt)
_crossenv_first_req = $(if $(strip $(1)),$(if $(call _crossenv_req_set,$(firstword $(1))),$(call _crossenv_req_set,$(firstword $(1))),$(call _crossenv_first_req,$(wordlist 2,$(words $(1)),$(1)))))
CROSSENV_COMMON_DEFAULT = $(call _crossenv_req_set,$(CROSSENV_COMMON_PATH)/requirements-default)
CROSSENV_LEGACY_DEFAULT = $(call _crossenv_req_set,$(CROSSENV_CONFIG_PATH)/requirements-default)
CROSSENV_CONFIG_DEFAULT = $(or $(CROSSENV_COMMON_DEFAULT),$(CROSSENV_LEGACY_DEFAULT))
CROSSENV_PATH = $(abspath $(WORK_DIR)/crossenv-$(CROSSENV_WHEEL)/)

# Shared and wheel-local crossenv requirements, searched before the legacy
# Python SPK definitions. Exact wheel-version files are preferred, then files
# tagged for the active Python ABI (-py314).
# PYTHON_PACKAGE is exported into requirement sub-makes, but the Python work
# directory is not always present there. Derive the Python major.minor from
# python312-style names so versioned wheel requirements can still be selected.
CROSSENV_PYTHON_MAJOR_MINOR = $(or $(shell echo '$(PYTHON_PACKAGE)' | sed -nE 's/^python([0-9])([0-9]+)$$/\1.\2/p'),$(PYTHON_PKG_VERS_MAJOR_MINOR))
CROSSENV_PYTHON_TAG = $(subst .,,$(CROSSENV_PYTHON_MAJOR_MINOR))
CROSSENV_WHEEL_NAMES = $(WHEEL_NAME) $(if $(findstring _,$(WHEEL_NAME)),$(subst _,-,$(WHEEL_NAME)))
CROSSENV_WHEEL_DIRS = $(foreach n,$(CROSSENV_WHEEL_NAMES),$(wildcard \
	$(BASEDIR)/python/$(n)-*/crossenv \
	$(BASEDIR)/python/$(n)/crossenv))

CROSSENV_WHEEL_VERSION_PY_REQUIREMENTS = $(call _crossenv_first_req,$(foreach d,$(CROSSENV_WHEEL_DIRS),$(foreach n,$(CROSSENV_WHEEL_NAMES),$(d)/requirements-$(n)-$(WHEEL_VERSION)-py$(CROSSENV_PYTHON_TAG))))
CROSSENV_WHEEL_VERSION_REQUIREMENTS = $(call _crossenv_first_req,$(foreach d,$(CROSSENV_WHEEL_DIRS),$(foreach n,$(CROSSENV_WHEEL_NAMES),$(d)/requirements-$(n)-$(WHEEL_VERSION))))
CROSSENV_WHEEL_PY_REQUIREMENTS = $(call _crossenv_first_req,$(foreach d,$(CROSSENV_WHEEL_DIRS),$(foreach n,$(CROSSENV_WHEEL_NAMES),$(d)/requirements-$(n)-py$(CROSSENV_PYTHON_TAG))))
CROSSENV_WHEEL_REQUIREMENTS = $(call _crossenv_first_req,$(foreach d,$(CROSSENV_WHEEL_DIRS),$(foreach n,$(CROSSENV_WHEEL_NAMES),$(d)/requirements-$(n))))

CROSSENV_SHARED_VERSION_PY_REQUIREMENTS = $(call _crossenv_first_req,$(foreach n,$(CROSSENV_WHEEL_NAMES),$(CROSSENV_COMMON_PATH)/requirements-$(n)-$(WHEEL_VERSION)-py$(CROSSENV_PYTHON_TAG)))
CROSSENV_SHARED_VERSION_REQUIREMENTS = $(call _crossenv_first_req,$(foreach n,$(CROSSENV_WHEEL_NAMES),$(CROSSENV_COMMON_PATH)/requirements-$(n)-$(WHEEL_VERSION)))
CROSSENV_SHARED_PY_REQUIREMENTS = $(call _crossenv_first_req,$(foreach n,$(CROSSENV_WHEEL_NAMES),$(CROSSENV_COMMON_PATH)/requirements-$(n)-py$(CROSSENV_PYTHON_TAG)))
CROSSENV_SHARED_REQUIREMENTS = $(call _crossenv_first_req,$(foreach n,$(CROSSENV_WHEEL_NAMES),$(CROSSENV_COMMON_PATH)/requirements-$(n)))

CROSSENV_LEGACY_VERSION_REQUIREMENTS = $(call _crossenv_first_req,$(foreach n,$(CROSSENV_WHEEL_NAMES),$(CROSSENV_CONFIG_PATH)/requirements-$(n)-$(WHEEL_VERSION)))
CROSSENV_LEGACY_REQUIREMENTS = $(call _crossenv_first_req,$(foreach n,$(CROSSENV_WHEEL_NAMES),$(CROSSENV_CONFIG_PATH)/requirements-$(n)))

###

ifeq ($(strip $(PRE_CROSSENV_TARGET)),)
PRE_CROSSENV_TARGET = pre_crossenv_target
else
$(PRE_CROSSENV_TARGET): crossenv_msg_target
endif
ifeq ($(strip $(CROSSENV_TARGET)),)
CROSSENV_TARGET = build_crossenv_target
else
$(CROSSENC_TARGET): $(CROSSENV_WHEEL_TARGET)
endif
ifeq ($(strip $(POST_CROSSENV_TARGET)),)
POST_CROSSENV_TARGET = post_crossenv_target
else
$(POST_CROSSENV_TARGET): $(CROSSENV_TARGET)
endif

###

# Check wheel-local <wheel>-<version> files first, then shared python/crossenv
# <wheel>-<version>, <wheel>, then the legacy Python SPK files and default.
ifneq ($(strip $(CROSSENV_WHEEL_VERSION_PY_REQUIREMENTS)),)
CROSSENV_WHEEL = $(WHEEL_NAME)-$(WHEEL_VERSION)
CROSSENV_REQUIREMENTS = $(CROSSENV_WHEEL_VERSION_PY_REQUIREMENTS)
else ifneq ($(strip $(CROSSENV_WHEEL_VERSION_REQUIREMENTS)),)
CROSSENV_WHEEL = $(WHEEL_NAME)-$(WHEEL_VERSION)
CROSSENV_REQUIREMENTS = $(CROSSENV_WHEEL_VERSION_REQUIREMENTS)
else ifneq ($(strip $(CROSSENV_WHEEL_PY_REQUIREMENTS)),)
CROSSENV_WHEEL = $(WHEEL_NAME)
CROSSENV_REQUIREMENTS = $(CROSSENV_WHEEL_PY_REQUIREMENTS)
else ifneq ($(strip $(CROSSENV_WHEEL_REQUIREMENTS)),)
CROSSENV_WHEEL = $(WHEEL_NAME)
CROSSENV_REQUIREMENTS = $(CROSSENV_WHEEL_REQUIREMENTS)
else ifneq ($(strip $(CROSSENV_SHARED_VERSION_PY_REQUIREMENTS)),)
CROSSENV_WHEEL = $(WHEEL_NAME)-$(WHEEL_VERSION)
CROSSENV_REQUIREMENTS = $(CROSSENV_SHARED_VERSION_PY_REQUIREMENTS)
else ifneq ($(strip $(CROSSENV_SHARED_VERSION_REQUIREMENTS)),)
CROSSENV_WHEEL = $(WHEEL_NAME)-$(WHEEL_VERSION)
CROSSENV_REQUIREMENTS = $(CROSSENV_SHARED_VERSION_REQUIREMENTS)
else ifneq ($(strip $(CROSSENV_SHARED_PY_REQUIREMENTS)),)
CROSSENV_WHEEL = $(WHEEL_NAME)
CROSSENV_REQUIREMENTS = $(CROSSENV_SHARED_PY_REQUIREMENTS)
else ifneq ($(strip $(CROSSENV_SHARED_REQUIREMENTS)),)
CROSSENV_WHEEL = $(WHEEL_NAME)
CROSSENV_REQUIREMENTS = $(CROSSENV_SHARED_REQUIREMENTS)
else ifneq ($(strip $(CROSSENV_LEGACY_VERSION_REQUIREMENTS)),)
CROSSENV_WHEEL = $(WHEEL_NAME)-$(WHEEL_VERSION)
CROSSENV_REQUIREMENTS = $(CROSSENV_LEGACY_VERSION_REQUIREMENTS)
else ifneq ($(strip $(CROSSENV_LEGACY_REQUIREMENTS)),)
CROSSENV_WHEEL = $(WHEEL_NAME)
CROSSENV_REQUIREMENTS = $(CROSSENV_LEGACY_REQUIREMENTS)
else
CROSSENV_WHEEL = default
CROSSENV_REQUIREMENTS = $(CROSSENV_CONFIG_DEFAULT)
endif

# Completion status file
CROSSENV_COOKIE = $(WORK_DIR)/.crossenv-$(CROSSENV_WHEEL)_done

###

# default pip, setuptools and wheel packages to
# install in crossenv/build and crossenv/cross
CROSSENV_ALL_REQUIREMENTS = $(wildcard $(CROSSENV_REQUIREMENTS) $(CROSSENV_CONFIG_DEFAULT))
CROSSENV_BUILD_REQUIREMENTS = $(filter-out %-cross.txt %-wheelhouse.txt,$(CROSSENV_ALL_REQUIREMENTS))
CROSSENV_CROSS_REQUIREMENTS = $(filter %-cross.txt,$(CROSSENV_ALL_REQUIREMENTS))
_crossenv_grep_version = $(if $(strip $(2)),$(shell grep -h -E '$(1)' $(2) | head -1 | sed -E 's/.*[<>=]=//'))
ifneq ($(strip $(CROSSENV_ALL_REQUIREMENTS)),)
CROSSENV_BUILD_PIP_VERSION = $(call _crossenv_grep_version,(^build:|^)pip[<>=]=,$(CROSSENV_BUILD_REQUIREMENTS))
CROSSENV_CROSS_PIP_VERSION = $(or $(call _crossenv_grep_version,(^cross:|^)pip[<>=]=,$(CROSSENV_CROSS_REQUIREMENTS)),$(call _crossenv_grep_version,^cross:pip[<>=]=,$(CROSSENV_ALL_REQUIREMENTS)),$(CROSSENV_BUILD_PIP_VERSION))
CROSSENV_BUILD_SETUPTOOLS_VERSION = $(call _crossenv_grep_version,(^build:|^)setuptools[<>=]=,$(CROSSENV_BUILD_REQUIREMENTS))
CROSSENV_CROSS_SETUPTOOLS_VERSION = $(or $(call _crossenv_grep_version,(^cross:|^)setuptools[<>=]=,$(CROSSENV_CROSS_REQUIREMENTS)),$(call _crossenv_grep_version,^cross:setuptools[<>=]=,$(CROSSENV_ALL_REQUIREMENTS)),$(CROSSENV_BUILD_SETUPTOOLS_VERSION))
CROSSENV_BUILD_WHEEL_VERSION = $(call _crossenv_grep_version,(^build:|^)wheel[<>=]=,$(CROSSENV_BUILD_REQUIREMENTS))
CROSSENV_CROSS_WHEEL_VERSION = $(or $(call _crossenv_grep_version,(^cross:|^)wheel[<>=]=,$(CROSSENV_CROSS_REQUIREMENTS)),$(call _crossenv_grep_version,^cross:wheel[<>=]=,$(CROSSENV_ALL_REQUIREMENTS)),$(CROSSENV_BUILD_WHEEL_VERSION))
endif

CROSSENV_BUILD_PIP ?= pip$(if $(CROSSENV_BUILD_PIP_VERSION),==$(CROSSENV_BUILD_PIP_VERSION))
CROSSENV_CROSS_PIP ?= pip$(if $(CROSSENV_CROSS_PIP_VERSION),==$(CROSSENV_CROSS_PIP_VERSION))
CROSSENV_BUILD_SETUPTOOLS ?= setuptools$(if $(CROSSENV_BUILD_SETUPTOOLS_VERSION),==$(CROSSENV_BUILD_SETUPTOOLS_VERSION))
CROSSENV_CROSS_SETUPTOOLS ?= setuptools$(if $(CROSSENV_CROSS_SETUPTOOLS_VERSION),==$(CROSSENV_CROSS_SETUPTOOLS_VERSION))
CROSSENV_BUILD_WHEEL ?= wheel$(if $(CROSSENV_BUILD_WHEEL_VERSION),==$(CROSSENV_BUILD_WHEEL_VERSION))
CROSSENV_CROSS_WHEEL ?= wheel$(if $(CROSSENV_CROSS_WHEEL_VERSION),==$(CROSSENV_CROSS_WHEEL_VERSION))

###

ifeq ($(WHEEL_TYPE),wheelhouse)
EXTRA_PIP_ARGS = --find-links file://$(WHEELHOUSE)
endif

###

crossenv_msg_target:
ifneq ($(WHEEL_NAME),)
	@$(MSG) "Preparing crossenv for $(NAME) - [$(WHEEL_NAME)==$(WHEEL_VERSION)]"
else
	@$(MSG) "Preparing crossenv for $(NAME) - [default]"
endif

.PHONY: show-crossenv
show-crossenv:
	@$(MSG) "Selected crossenv: $(CROSSENV_WHEEL)"
	@printf '  requirements:\n' ; \
	for req in $(CROSSENV_REQUIREMENTS) ; do printf '    %s\n' "$$req" ; done
	@printf '  bootstrap: pip=%s setuptools=%s wheel=%s\n' \
	   '$(CROSSENV_BUILD_PIP_VERSION)' \
	   '$(CROSSENV_BUILD_SETUPTOOLS_VERSION)' \
	   '$(CROSSENV_BUILD_WHEEL_VERSION)'
	@printf '  frontend: %s\n' '$(or $(WHEELS_BUILD_FRONTEND),pip)'
	@printf '  autodetect: %s\n' '$(if $(filter 0,$(WHEELS_AUTODETECT)),disabled,enabled)'

# Create per-arch caching directory:
# PIP_CACHE_DIR defaults to $(WORK_DIR)/pip
pre_crossenv_target: crossenv_msg_target
	@if [ -n "$(PIP_CACHE_OPT)" ] ; then \
	   mkdir -p $(PIP_CACHE_DIR) ; \
	fi; \

###

crossenv-%: SHELL:=/bin/bash
crossenv-%:
	@$(MSG) $(MAKE) ARCH=\"$(firstword $(subst -, ,$*))\" TCVERSION=\"$(lastword $(subst -, ,$*))\" WHEEL_NAME=\"$(WHEEL_NAME)\" WHEEL_VERSION=\"$(WHEEL_VERSION)\" WHEEL_DEPENDENCY=\"$(WHEEL_DEPENDENCY)\" crossenv
	@MAKEFLAGS= $(MAKE) ARCH="$(firstword $(subst -, ,$*))" TCVERSION="$(lastword $(subst -, ,$*))" WHEEL_NAME="$(WHEEL_NAME)" WHEEL_VERSION="$(WHEEL_VERSION)" WHEEL_DEPENDENCY=\"$(WHEEL_DEPENDENCY)\" $(WHEEL_SUBMAKE_VARS) crossenv --no-print-directory

####

# If python paths not-defined then use package default
ifeq ($(PYTHON_INSTALL_PREFIX),)
PYTHON_INSTALL_PREFIX = $(INSTALL_PREFIX)
endif
ifeq ($(PYTHON_STAGING_INSTALL_PREFIX),)
PYTHON_STAGING_INSTALL_PREFIX = $(STAGING_INSTALL_PREFIX)
endif

# Mandatory for rustc wheel building at crossenv preparation time
# --> Using python-cc.mk defined variable when cross-compiling wheels at subsequent steps!
export PYO3_CROSS_LIB_DIR = $(PYTHON_STAGING_INSTALL_PREFIX)/lib/
export PYO3_CROSS_INCLUDE_DIR = $(PYTHON_STAGING_INSTALL_PREFIX)/include/
# Mandatory of using OPENSSL_*_DIR starting with cryptography version >= 40
# https://docs.rs/openssl/latest/openssl/#automatic
export OPENSSL_LIB_DIR = $(OPENSSL_STAGING_INSTALL_PREFIX)/lib/
export OPENSSL_INCLUDE_DIR = $(OPENSSL_STAGING_INSTALL_PREFIX)/include/

# set PYTHONPATH for spksrc.python-module.mk
export PYTHONPATH = $(PYTHON_LIB_NATIVE):$(PYTHON_STAGING_INSTALL_PREFIX)/lib/python$(PYTHON_PKG_VERS_MAJOR_MINOR)/site-packages/

###

# Create the crossenv in preparation for
# cross-compiling all the necessary wheels
#
# To validate crossenv parameters:
#    $ work-<arch>-<version>/crossenv/cross/bin/python
#    >>> import sys
#    >>> sys.path
#
# crossenv stubs platform.libc_ver() as ("", ""), which some builds read as musl
# (curl_cffi); DSM is glibc on every arch, so the stub reports TC_GLIBC.
define crossenv_libc_glibc
    @set -o pipefail; { \
    $(MSG) "platform.libc_ver(): glibc $(TC_GLIBC), not crossenv's empty stub" ; \
    sed -i '/^def libc_ver/,/return/ s/return ("", "")/return ("glibc", "$(TC_GLIBC)")/' $(CROSSENV_PATH)/lib/platform-patch.py ; \
    grep -q 'return ("glibc", "[0-9][0-9.]*")' $(CROSSENV_PATH)/lib/platform-patch.py ; \
    } > >(tee --append $(CROSSENV_LOG)) 2>&1 ; [ $${PIPESTATUS[0]} -eq 0 ] || false
endef

build_crossenv_target: SHELL:=/bin/bash
build_crossenv_target: pre_crossenv_target
	@set -o pipefail; { \
	$(MSG) $$(printf "%s MAKELEVEL: %02d, PARALLEL_MAKE: %s, ARCH: %s, CROSSENV: %s\n" "$$(date +%Y%m%d-%H%M%S)" $(MAKELEVEL) "$(PARALLEL_MAKE)" "$(ARCH)-$(TCVERSION)" "$(CROSSENV_WHEEL)") | tee --append $(STATUS_LOG) ; \
	$(MSG) Python sources: $(wildcard $(PYTHON_WORK_DIR)/Python-[0-9]*) ; \
	$(MSG) crossenv requirement definition: $(CROSSENV_REQUIREMENTS) ; \
	mkdir -p $(PYTHON_LIB_CROSS) ; \
	cp -RL $(HOSTPYTHON_LIB_NATIVE) $(abspath $(PYTHON_LIB_CROSS)/../) ; \
	echo $(PYTHON_NATIVE) -m crossenv $(abspath $(PYTHON_WORK_DIR)/install/$(PYTHON_INSTALL_PREFIX)/bin/python$(PYTHON_PKG_VERS_MAJOR_MINOR)) \
	                        --cc $(call tc,gcc) \
	                        --cxx $(call tc,c++) \
	                        --ar $(call tc,ar) \
	                        --sysroot $(TC_WORK_DIR)/$(TC_TARGET)/$(TC_SYSROOT) \
	                        --env LIBRARY_PATH= \
	                        --machine $(TC_TARGET) \
	                        "$(CROSSENV_PATH)" ; \
	$(RUN) $(PYTHON_NATIVE) -m crossenv $(abspath $(PYTHON_WORK_DIR)/install/$(PYTHON_INSTALL_PREFIX)/bin/python$(PYTHON_PKG_VERS_MAJOR_MINOR)) \
	                        --cc $(call tc,gcc) \
	                        --cxx $(call tc,c++) \
	                        --ar $(call tc,ar) \
	                        --sysroot $(TC_WORK_DIR)/$(TC_TARGET)/$(TC_SYSROOT) \
	                        --env LIBRARY_PATH= \
	                        --machine $(TC_TARGET) \
	                        "$(CROSSENV_PATH)" ; \
	} > >(tee --append $(CROSSENV_LOG)) 2>&1 ; [ $${PIPESTATUS[0]} -eq 0 ] || false
	$(crossenv_libc_glibc)
ifeq ($(CROSSENV_WHEEL),default)
	@set -o pipefail; { \
	$(MSG) Setting default crossenv $(CROSSENV_PATH) ; \
	$(MSG) ln -sf crossenv-default $(WORK_DIR)/crossenv ; \
	$(RUN) rm -f $(WORK_DIR)/crossenv ; \
	$(RUN) ln -sf crossenv-default $(WORK_DIR)/crossenv ; \
	} > >(tee --append $(CROSSENV_LOG)) 2>&1 ; [ $${PIPESTATUS[0]} -eq 0 ] || false
endif
	@set -o pipefail; { \
	$(RUN) wget --no-verbose --timeout=30 --tries=$(or $(DOWNLOAD_TRIES),2) --waitretry=10 --retry-connrefused \
	     --retry-on-http-error=429,500,502,503,504 -O $(CROSSENV_PATH)/build/get-pip.py \
	     https://bootstrap.pypa.io/get-pip.py || { echo "ERROR: cannot download get-pip.py" ; exit 1 ; } ; \
	$(RUN) chmod 755 $(CROSSENV_PATH)/build/get-pip.py ; \
	. $(CROSSENV_PATH)/bin/activate ; \
	$(MSG) crossenv-$(CROSSENV_WHEEL)/build default packages: $(CROSSENV_BUILD_PIP), $(CROSSENV_BUILD_SETUPTOOLS), $(CROSSENV_BUILD_WHEEL) ; \
	$(RUN) $$(which build-python) $(CROSSENV_PATH)/build/get-pip.py $(CROSSENV_BUILD_PIP) --no-setuptools --no-wheel --disable-pip-version-check || exit 1 ; \
	$(RUN) $$(which build-pip) $(PIP_BASIC_OPT) --cache-dir $(PIP_CACHE_DIR) install $(CROSSENV_BUILD_SETUPTOOLS) $(CROSSENV_BUILD_WHEEL) || exit 1 ; \
	$(MSG) crossenv-$(CROSSENV_WHEEL)/cross default packages: $(CROSSENV_CROSS_PIP), $(CROSSENV_CROSS_SETUPTOOLS), $(CROSSENV_CROSS_WHEEL) ; \
	$(RUN) $$(which cross-python) $(CROSSENV_PATH)/build/get-pip.py $(CROSSENV_CROSS_PIP) --no-setuptools --no-wheel --disable-pip-version-check || exit 1 ; \
	$(RUN) $$(which cross-pip) $(PIP_BASIC_OPT) --cache-dir $(PIP_CACHE_DIR) install $(CROSSENV_CROSS_SETUPTOOLS) $(CROSSENV_CROSS_WHEEL) ; \
	} > >(tee --append $(CROSSENV_LOG)) 2>&1 ; [ $${PIPESTATUS[0]} -eq 0 ] || false
	@$(MSG) $(MAKE) \
		ARCH=$(ARCH) \
		TCVERSION=$(TCVERSION) \
		REQUIREMENT=\"$(CROSSENV_REQUIREMENTS)\" \
		REQUIREMENT_GOAL=\"crossenv-install-$(CROSSENV_WHEEL)\" \
		requirement
	@MAKEFLAGS= $(MAKE) \
		ARCH=$(ARCH) \
		TCVERSION=$(TCVERSION) \
		REQUIREMENT="$(CROSSENV_REQUIREMENTS)" \
		REQUIREMENT_GOAL="crossenv-install-$(CROSSENV_WHEEL)" \
		$(WHEEL_SUBMAKE_VARS) \
		requirement

### 
### crossenv-install-<crossenv>
###    <crossenv> = $(lastword $(subst -, ,$*)) being <wheel>-<version>, <wheel> or default
###
### WHEELS_PATCH_DIR_<wheel> patches apply to wheelhouse source builds only;
### build-side wheels keep using the prebuilt artifacts.
###
crossenv-install-%: SHELL:=/bin/bash
crossenv-install-%:
	@set -o pipefail; { \
	. $(BASEDIR)/mk/spksrc.python/wheel-helpers.sh ; \
	. $(abspath $(WORK_DIR)/crossenv-$*)/bin/activate ; \
	if [ -e "$(abspath $(WORK_DIR)/crossenv-$*)/bin/activate" ] ; then \
	   export PATH=$(abspath $(WORK_DIR)/crossenv-$*)/build/bin:$${PATH} ; \
	   $(MSG) "environment: [$(TC_VARS_ENV)]" ; \
	   $(MSG) "crossenv: [$(abspath $(WORK_DIR)/crossenv-$*)/bin/activate]" ; \
	   $(MSG) "python: [$$(which $(if $(filter wheelhouse,$(WHEEL_TYPE)),cross,$(WHEEL_TYPE))-python)]" ; \
	else \
	   echo "ERROR: crossenv not found!" ; \
	   exit 2 ; \
	fi ; \
	_python_bin=$$(which $(if $(filter wheelhouse,$(WHEEL_TYPE)),cross,$(WHEEL_TYPE))-python) ; \
	_pip_requirement="$(WHEEL_NAME)==$(WHEEL_VERSION)" ; \
	_patch_no_index="0" ; \
	_source_dir="" ; \
	wheel_find_sdist "$(WHEEL_NAME)" "$(WHEEL_VERSION)" "$(PIP_DISTRIB_DIR)" ; \
	localPATCHES=($(call wheel_patch_files,$(WHEEL_NAME))) ; \
	if [ $${#localPATCHES[@]} -gt 0 ] && [ "$(WHEEL_TYPE)" = "wheelhouse" ]; then \
	   _wheel_file=$$(ls $(WHEELHOUSE)/$(WHEEL_NAME)-$(WHEEL_VERSION)-*.whl 2>/dev/null | head -1) ; \
	   if [ -n "$$_wheel_file" ]; then \
	      _pip_requirement="$$_wheel_file" ; \
	   else \
	      if [ -z "$$WHEEL_SDIST" ]; then echo "ERROR: missing sdist for patching $(WHEEL_NAME)-$(WHEEL_VERSION)" >&2 ; exit 2 ; fi ; \
	      _patch_dir=$(abspath $(WORK_DIR)/patched-wheels/$(WHEEL_NAME)-$(WHEEL_VERSION)) ; \
	      sh $(BASEDIR)/mk/spksrc.wheel/patch-sdist.sh "$$WHEEL_SDIST" "$$_patch_dir" "$${localPATCHES[@]}" || exit 1 ; \
	      _pip_requirement="$$_patch_dir" ; \
	      _source_dir="$$_patch_dir" ; \
	      _patch_no_index="1" ; \
	   fi ; \
	fi ; \
	_automeson="0" ; \
	if [ "$(WHEELS_AUTODETECT)" != "0" ] && [ -z "$(WHEEL_URL)" ]; then \
	   _detect_source="$$_source_dir" ; \
	   if [ -z "$$_detect_source" ]; then \
	      if [ -d "$$_pip_requirement" ]; then _detect_source="$$_pip_requirement" ; \
	      else _detect_source="$$WHEEL_SDIST" ; fi ; \
	   fi ; \
	   if [ -n "$$_detect_source" ]; then \
	      wheel_detect_backend "$(WHEEL_BACKEND_SCRIPT)" "$$_detect_source" ; \
	      wheel_report_backend ; \
	      if [ "$$WHEEL_KIND" = "meson" ]; then _automeson=1; fi ; \
	      if [ $${#WHEEL_AUTO_REQS[@]} -gt 0 ] && [ "$(CROSSENV_WHEEL)" = "default" ] && [ "$(WHEEL_TYPE)" != "build" ]; then \
	         wheel_missing_reqs "$$(which build-python)" "$${WHEEL_AUTO_REQS[@]}" ; \
	         if [ $${#WHEEL_MISSING_REQS[@]} -gt 0 ]; then \
	            $(MSG) "Installing autodetected build requirements" ; \
	            $(RUN) $$(which build-python) -m pip install --cache-dir $(PIP_CACHE_DIR) $(PIP_BASIC_OPT) $(PIP_CACHE_OPT) "$${WHEEL_MISSING_REQS[@]}" || exit 1 ; \
	         fi ; \
	      fi ; \
	   fi ; \
	fi ; \
	printf "[binaries]\npython = '$(abspath $(WORK_DIR)/crossenv-$*)/cross/bin/python3'\n" > $(MESON_PYTHON_CROSS_FILE) ; \
	_meson_cross_args=() ; \
	if { [ -n "$(filter [$(WHEEL_NAME)],$(WHEELS_MESON))" ] || [ "$$_automeson" = "1" ]; } && [ "$(WHEEL_TYPE)" != "build" ]; then \
	   if [ -f "$(WORK_DIR)/tc_vars.meson-cross" ]; then \
	      _meson_cross_args+=("-Csetup-args=--cross-file=$(WORK_DIR)/tc_vars.meson-cross") ; \
	   fi ; \
	   if [ -f "$(WORK_DIR)/tc_vars.meson-properties" ]; then \
	      _meson_cross_args+=("-Csetup-args=--cross-file=$(WORK_DIR)/tc_vars.meson-properties") ; \
	   fi ; \
	   if [ -f "$(MESON_PYTHON_CROSS_FILE)" ]; then \
	      _meson_cross_args+=("-Csetup-args=--cross-file=$(MESON_PYTHON_CROSS_FILE)") ; \
	   fi ; \
	fi ; \
	_wheel_pkgconfig="$(call wheel_crossenv_pkgconfig,$(abspath $(WORK_DIR)/crossenv-$*))" ; \
	mapfile -t _wheel_config_args < <(wheel_config_args "" "$(call wheel_config_settings,$(WHEEL_NAME))") ; \
	if [ -n "$(filter [$(WHEEL_NAME)],$(WHEELS_SETUPTOOLS_SCM_PRETEND_VERSION))" ]; then \
	   export SETUPTOOLS_SCM_PRETEND_VERSION="$(WHEEL_VERSION)" ; \
	fi ; \
	_cmd=( "$$_python_bin" -m pip install --cache-dir "$(PIP_CACHE_DIR)" $(EXTRA_PIP_ARGS) ) ; \
	if [ "$$_patch_no_index" = "1" ]; then \
	   _cmd+=( --no-index --find-links "file://$$_patch_dir" ) ; \
	fi ; \
	_cmd+=( "$${_meson_cross_args[@]}" "$${_wheel_config_args[@]}" --no-build-isolation --disable-pip-version-check "$$_pip_requirement" ) ; \
	_env_args=( "LD_LIBRARY_PATH=$(STAGING_INSTALL_PREFIX)/lib:$${LD_LIBRARY_PATH}" "PKG_CONFIG_PATH=$${_wheel_pkgconfig}:$(STAGING_INSTALL_PREFIX)/lib/pkgconfig:$${PKG_CONFIG_PATH}" "PATH=$${PATH}" ) ; \
	$(MSG) env "$${_env_args[@]}" "$${_cmd[*]}" ; \
	$(RUN) env "$${_env_args[@]}" "$${_cmd[@]}" ; \
	} > >(tee --append $(CROSSENV_LOG)) 2>&1 ; [ $${PIPESTATUS[0]} -eq 0 ] || false

##
## python-cc.mk
##
$(CROSSENV_PATH)/build/python-cc.mk:
	@$(MSG) "crossenv environment definition: $@"
	@mkdir -p $(CROSSENV_PATH)/build
	@echo BUILD_ARCH=$(shell expr "$(TC_TARGET)" : '\([^-]*\)' ) > $@
	@echo HOST_ARCH=$(HOST_ARCH) >> $@
	@echo CROSSENV_PATH=$(CROSSENV_PATH) >> $@
	@echo CROSSENV=$(CROSSENV_PATH)/bin/activate >> $@
	@echo HOSTPYTHON=$(abspath $(PYTHON_WORK_DIR)/$(PYTHON_PKG_DIR)/hostpython) >> $@
	@echo HOSTPYTHON_LIB_NATIVE=$(HOSTPYTHON_LIB_NATIVE) >> $@
	@echo PYTHON_NATIVE=$(PYTHON_NATIVE) >> $@
	@echo PYTHON_NATIVE_PATH=$(PYTHON_NATIVE_PATH) >> $@
	@echo PYTHON_LIB_NATIVE=$(PYTHON_LIB_NATIVE) >> $@
	@echo PYTHON_LIB_CROSS=$(PYTHON_LIB_CROSS) >> $@
	@echo PYTHON_SITE_PACKAGES_NATIVE=$(BASEDIR)/native/$(PYTHON_PKG_NAME)/work-native/install/usr/local/lib/python$(PYTHON_PKG_VERS_MAJOR_MINOR)/site-packages >> $@
	@echo PYTHON_INTERPRETER=$(PYTHON_INSTALL_PREFIX)/bin/python$(PYTHON_PKG_VERS_MAJOR_MINOR) >> $@
	@echo PYTHON_VERSION=$(PYTHON_PKG_VERS_MAJOR_MINOR) >> $@
	@echo PYTHON_LIB_DIR=lib/python$(PYTHON_PKG_VERS_MAJOR_MINOR) >> $@
	@echo PYTHON_INC_DIR=include/python$(PYTHON_PKG_VERS_MAJOR_MINOR) >> $@
	@echo PYO3_CROSS_LIB_DIR=$(abspath $(PYTHON_STAGING_INSTALL_PREFIX)/lib) >> $@
	@echo PYO3_CROSS_INCLUDE_DIR=$(abspath $(PYTHON_STAGING_INSTALL_PREFIX)/include) >> $@
	@echo CMAKE_TOOLCHAIN_FILE=$(abspath $(WORK_DIR)/tc_vars.cmake) >> $@
	@echo OPENSSL_LIB_DIR=$(abspath $(PYTHON_STAGING_INSTALL_PREFIX)/lib) >> $@
	@echo OPENSSL_INCLUDE_DIR=$(abspath $(PYTHON_STAGING_INSTALL_PREFIX)/include) >> $@
	@echo PIP=$(BASEDIR)/native/$(PYTHON_PKG_NAME)/work-native/install/usr/local/bin/pip >> $@
	@echo CROSS_COMPILE_WHEELS=1 >> $@
	@echo ADDITIONAL_WHEEL_BUILD_ARGS=--no-build-isolation >> $@
	@echo CROSSENV_REQUIREMENTS=$(CROSSENV_REQUIREMENTS) >> $@
	@echo CROSSENV_BUILD_PIP=$(CROSSENV_BUILD_PIP_VERSION) >> $@
	@echo CROSSENV_BUILD_SETUPTOOLS=$(CROSSENV_BUILD_SETUPTOOLS_VERSION) >> $@
	@echo CROSSENV_BUILD_WHEEL=$(CROSSENV_WHEEL_VERSION) >> $@
	@echo CROSSENV_CROSS_PIP=$(CROSSENV_CROSS_PIP_VERSION) >> $@
	@echo CROSSENV_CROSS_SETUPTOOLS=$(CROSSENV_CROSS_SETUPTOOLS_VERSION) >> $@
	@echo CROSSENV_CROSS_WHEEL=$(CROSSENV_CROSS_WHEEL_VERSION) >> $@

post_crossenv_target: $(CROSSENV_TARGET) $(CROSSENV_PATH)/build/python-cc.mk
	@$(MSG) "Package list for $(CROSSENV_PATH)/build:"
	@. $(CROSSENV_PATH)/bin/activate ; \
	   $(RUN) $$(which build-pip) list
	@$(MSG) "Package list for $(CROSSENV_PATH)/cross:"
	@. $(CROSSENV_PATH)/bin/activate ; \
	   $(RUN) $$(which cross-pip) list

ifeq ($(wildcard $(CROSSENV_COOKIE)),)
crossenv: $(CROSSENV_COOKIE)

$(CROSSENV_COOKIE): $(POST_CROSSENV_TARGET) $(if $(wildcard $(CROSSENV_REQUIREMENTS)),$(CROSSENV_REQUIREMENTS))
	$(create_target_dir)
	@touch -f $@
else
crossenv: ;
endif
