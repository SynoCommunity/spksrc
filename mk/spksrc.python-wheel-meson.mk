###############################################################################
# spksrc.python-wheel-meson.mk
#
# python-meson wheel build
#
# By default uses $(CROSSENV)/bin/cross-python -m build
# Although can also work using $(CROSSENV)/cross-python -m pip
#
# configure part of the wheel process uses:
#     pip: --config-settings=setup-args='<value>'
#   build: -Csetup-args='<value>'
#
# install using python wheel process uses:
#     pip: --config-settings=install-args='<value>'
#   build: -Cinstall-args='<value>'
#
###############################################################################

# Setup common directories

# Existing standalone meson wheels keep using python -m build by default;
# set WHEELS_BUILD_FRONTEND=pip to use pip instead.
WHEELS_BUILD_FRONTEND ?= build

# Common makefiles
include ../../mk/spksrc.common.mk

###

# If meta-spk python not available, build locally
ifdef PYTHON_PACKAGE
ifeq ($(wildcard $(PYTHON_PACKAGE_WORK_DIR)),)
DEPENDS += cross/$(PYTHON_PACKAGE)
endif
endif

###

# Define meson-python specific use-case
MESON_PYTHON = 1

# meson specific configurations
include ../../mk/spksrc.cross/env-meson.mk

# meson cross-file usage definition
include ../../mk/spksrc.cross/meson-crossfile.mk

# 1- Prepare the crossenv
# 2- Generate the per-dependency cross-file definition
ifeq ($(strip $(CONFIGURE_TARGET)),)
CONFIGURE_TARGET = prepare_crossenv meson_generate_crossfile
endif

ifeq ($(strip $(COMPILE_TARGET)),)
COMPILE_TARGET = build_meson_python_wheel
endif

ifeq ($(strip $(INSTALL_TARGET)),)
INSTALL_TARGET = install_meson_python_wheel
endif

###

# Define where is located the crossenv
CROSSENV_WHEEL_PATH = $(firstword $(wildcard $(WORK_DIR)/crossenv-$(or $(PKG_REAL_NAME),$(PKG_NAME))-$(PKG_VERS) $(WORK_DIR)/crossenv-$(or $(PKG_REAL_NAME),$(PKG_NAME)) $(WORK_DIR)/crossenv-default))

# If using spksrc.spk-meta/python.mk with PYTHON_STAGING_INSTALL_PREFIX defined
# then redirect STAGING_INSTALL_PREFIX so rust
# wheels can find openssl and other libraries

ifneq ($(wildcard $(PYTHON_STAGING_INSTALL_PREFIX)),)
STAGING_INSTALL_PREFIX := $(PYTHON_STAGING_INSTALL_PREFIX)
endif

###

### Prepare crossenv
prepare_crossenv:
	@$(MSG) $(MAKE) WHEEL_NAME=\"$(or $(PKG_REAL_NAME),$(PKG_NAME))\" WHEEL_VERSION=\"$(PKG_VERS)\" crossenv-$(ARCH)-$(TCVERSION)
	@MAKEFLAGS= $(MAKE) WHEEL_NAME="$(or $(PKG_REAL_NAME),$(PKG_NAME))" WHEEL_VERSION="$(PKG_VERS)" $(WHEEL_SUBMAKE_VARS) crossenv-$(ARCH)-$(TCVERSION) --no-print-directory

.PHONY: build_meson_python_wheel

build_meson_python_wheel: SHELL:=/bin/bash
build_meson_python_wheel:
	$(if $(wildcard $(CROSSENV_WHEEL_PATH)/build/python-cc.mk),$(eval $(file <$(CROSSENV_WHEEL_PATH)/build/python-cc.mk)))
	@set -o pipefail; { \
	. $(BASEDIR)/mk/spksrc.python/wheel-helpers.sh ; \
	. $(CROSSENV) ; \
	if [ -e "$(CROSSENV)" ] ; then \
	   export PATH=$(call dedup,$(CROSSENV_PATH)/cross/bin:$(CROSSENV_PATH)/build/bin:$(CROSSENV_PATH)/bin:$${PATH}, :) ; \
	   _wheel_pkgconfig="$(call wheel_crossenv_pkgconfig,$(CROSSENV_PATH))"; \
	   if [ -n "$$_wheel_pkgconfig" ]; then \
	      export PKG_CONFIG_PATH="$$_wheel_pkgconfig:$(STAGING_INSTALL_PREFIX)/lib/pkgconfig" ; \
	   else \
	      export PKG_CONFIG_PATH=$(STAGING_INSTALL_PREFIX)/lib/pkgconfig ; \
	   fi ; \
	   $(MSG) "- crossenv: [$(CROSSENV)]" ; \
	   $(MSG) "- meson: [$$(which meson)]" ; \
	   $(MSG) "- python: [$$(which cross-python)]" ; \
	else \
	   echo "ERROR: crossenv not found!" ; \
	   exit 2 ; \
	fi ; \
	$(MSG) "Injecting meson cross-files into pyproject config" ; \
	python3 $(BASEDIR)/mk/spksrc.python/meson-inject-cross-args.py \
	   $(MESON_BASE_DIR)/pyproject.toml \
	   $(filter --cross-file=%,$(CONFIGURE_ARGS)) ; \
	_python_bin=$$(which cross-python) ; \
	wheel_select_frontend "$(WHEELS_BUILD_FRONTEND)" "$$_python_bin" "" || exit 2 ; \
	mapfile -t _wheel_args < <(wheel_config_args "$(call wheel_build_args_global,$(WHEEL_META_NAME))" "$(call wheel_config_settings,$(WHEEL_META_NAME))") ; \
	if [ "$$WHEEL_FRONTEND" = build ]; then \
	   _cmd=( "$$_python_bin" -m build -w -n -x . \
	      $(foreach arg,$(CONFIGURE_ARGS),-Csetup-args="$(arg)" ) \
	      $(foreach arg,$(INSTALL_ARGS),-Cinstall-args="$(arg)" ) \
	      "$${_wheel_args[@]}" \
	      -Cbuilddir="$(BUILD_DIR)" \
	      --outdir "$(WHEELHOUSE)" \
	      --verbose ) ; \
	else \
	   _cmd=( "$$_python_bin" -m pip wheel $(PIP_BASIC_OPT) --no-deps --no-index --no-build-isolation --wheel-dir "$(WHEELHOUSE)" \
	      $(foreach arg,$(CONFIGURE_ARGS),-Csetup-args="$(arg)" ) \
	      $(foreach arg,$(INSTALL_ARGS),-Cinstall-args="$(arg)" ) \
	      "$${_wheel_args[@]}" \
	      -Cbuilddir="$(BUILD_DIR)" \
	      --verbose \
	      . ) ; \
	fi ; \
	$(MSG) "$${_cmd[*]}" ; \
	cd $(MESON_BASE_DIR) && env $(ENV_MESON) \
	   _PYTHON_HOST_PLATFORM="$(TC_TARGET)" \
	   PATH="$${PATH}" \
	   "$${_cmd[@]}" ; \
	} > >(tee --append $(WHEEL_LOG)) 2>&1 ; [ $${PIPESTATUS[0]} -eq 0 ] || false

.PHONY: install_meson_python_wheel

install_meson_python_wheel: SHELL:=/bin/bash
install_meson_python_wheel:
	@set -o pipefail; { \
	$(MSG) $(MAKE) REQUIREMENT=\"$(or $(PKG_REAL_NAME),$(PKG_NAME))==$(PKG_VERS)\" \
	               WHEEL_NAME=\"$(or $(PKG_REAL_NAME),$(PKG_NAME))\" \
	               WHEEL_VERSION=\"$(PKG_VERS)\" \
	               WHEEL_TYPE=\"cross\" \
	               wheel_install ; \
	MAKEFLAGS= $(MAKE) REQUIREMENT="$(or $(PKG_REAL_NAME),$(PKG_NAME))==$(PKG_VERS)" \
	                   WHEEL_NAME="$(or $(PKG_REAL_NAME),$(PKG_NAME))" \
	                   WHEEL_VERSION="$(PKG_VERS)" \
	                   WHEEL_TYPE="cross" \
	                   $(WHEEL_SUBMAKE_VARS) \
	                   --no-print-directory \
	                   wheel_install ; \
	} > >(tee --append $(WHEEL_LOG)) 2>&1 ; [ $${PIPESTATUS[0]} -eq 0 ] || false

###

# Use crossenv
include ../../mk/spksrc.python-crossenv.mk

## python wheel specific configurations
include ../../mk/spksrc.wheel/env.mk

## install wheel specific routines
include ../../mk/spksrc.wheel/install.mk

###

# call-up regular build process
include ../../mk/spksrc.cross-cc.mk
