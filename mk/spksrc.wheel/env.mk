###############################################################################
# spksrc.wheel/env.mk
#
# Configuration for python wheel build
#
# Pass meson cross file only when cross-compiling (different arch than host)
ifneq ($(findstring $(ARCH),$(x64_ARCHS)),$(ARCH))
MESON_CROSS_ARGS = -Csetup-args=--cross-file=$(WORK_DIR)/tc_vars.meson-cross \
	-Csetup-args=--cross-file=$(WORK_DIR)/tc_vars.meson-properties \
	-Csetup-args=--cross-file=$(MESON_PYTHON_CROSS_FILE)
endif

# Optional per-wheel metadata. Metadata files are loaded by wheel name from
# the matching wheel package directory:
#   python/<wheel>/wheel.mk
#   python/<wheel>/wheel-<version>.mk
#   python/<wheel>-*/wheel-<version>.mk
# Supported variables:
#   WHEELS_MESON                         wheels needing meson cross-file args
#   WHEELS_CONFIG_SETTINGS               pip/python-build config settings
#   WHEELS_BUILD_ARGS                    modern -C settings or legacy setup.py tokens
#   WHEELS_BUILD_FRONTEND                wheel build frontend (pip or build)
#   WHEELS_SETUPTOOLS_SCM_PRETEND_VERSION
#                                       wheels needing a setuptools_scm version
#   WHEELS_PATCH_DIR_<wheel>             conditional patch directories for sdists
#
# Values use the existing [wheel] section convention:
#   WHEELS_MESON += [numpy]
#   WHEELS_CONFIG_SETTINGS += [soxr] cmake.define.PYSOXR_STUB_GEN=OFF
WHEEL_META_NAME = $(or $(WHEEL_NAME),$(PKG_REAL_NAME),$(PKG_NAME))
WHEEL_META_VERSION = $(or $(WHEEL_VERSION),$(PKG_VERS))
WHEEL_META_FILES = $(sort $(wildcard \
	$(BASEDIR)/python/$(WHEEL_META_NAME)-*/wheel-$(WHEEL_META_VERSION).mk \
	$(BASEDIR)/python/$(subst _,-,$(WHEEL_META_NAME))-*/wheel-$(WHEEL_META_VERSION).mk \
	$(BASEDIR)/python/$(WHEEL_META_NAME)/wheel-$(WHEEL_META_VERSION).mk \
	$(BASEDIR)/python/$(subst _,-,$(WHEEL_META_NAME))/wheel-$(WHEEL_META_VERSION).mk \
	$(BASEDIR)/python/$(WHEEL_META_NAME)/wheel.mk \
	$(BASEDIR)/python/$(subst _,-,$(WHEEL_META_NAME))/wheel.mk))
WHEEL_META_NEW = $(filter-out $(WHEEL_META_LOADED),$(WHEEL_META_FILES))
ifneq ($(strip $(WHEEL_META_NEW)),)
-include $(WHEEL_META_NEW)
WHEEL_META_LOADED += $(WHEEL_META_NEW)
endif

# Optional automatic build-backend detection. When enabled, wheel sources are
# inspected for their PEP 517 build backend and declared build requirements.
# Meson cross-file arguments are applied automatically as a fallback to explicit
# WHEELS_MESON metadata. When no wheel-specific requirement file is selected,
# detected build requirements are installed in the build-side crossenv and, when
# a compatible binary wheel exists, also in the cross-side crossenv. Target
# crossenv binaries take precedence during cross compilation.
# Set WHEELS_AUTODETECT=0 to disable this probe.
WHEELS_AUTODETECT ?= 1
WHEEL_BACKEND_SCRIPT = $(BASEDIR)/mk/spksrc.python/detect-wheel-backend.py

# Wheel build frontend: pip (default) or build (python -m build).
# Exception-wheel packages default to build in spksrc.python-wheel*.mk.
WHEELS_BUILD_FRONTEND ?= pip
# Keep command-line/Makefile choices across the MAKEFLAGS= sub-make calls used
# by requirement/wheel processing. Pass them explicitly instead of exporting
# them globally, so package defaults do not leak into dependency builds.
WHEEL_SUBMAKE_VARS = WHEELS_BUILD_FRONTEND="$(WHEELS_BUILD_FRONTEND)" WHEELS_AUTODETECT="$(WHEELS_AUTODETECT)"

# Return the value of the [<name>] section from a list variable.
wheel_section_value = $(shell printf '%s\n' '$(2)' | sed -e 's/ \[/\n\[/g' | grep -i '^\[$(1)\]' | cut -f2 -d] | xargs)
wheel_build_args = $(call wheel_section_value,$(1),$(WHEELS_BUILD_ARGS))
# Exception-wheel packages describe a single wheel; allow unprefixed
# WHEELS_BUILD_ARGS when no [<name>] section is present.
wheel_build_args_global = $(or $(call wheel_build_args,$(1)),$(if $(filter [%,$(firstword $(WHEELS_BUILD_ARGS))),,$(WHEELS_BUILD_ARGS)))
wheel_config_settings = $(call wheel_section_value,$(1),$(WHEELS_CONFIG_SETTINGS))

# Collect pkg-config directories installed inside a crossenv's cross
# site-packages. Packages such as NumPy install their .pc files below the
# package tree rather than in lib/pkgconfig.
wheel_crossenv_pkgconfig = $(shell find $(1)/cross/lib/python$(PYTHON_PKG_VERS_MAJOR_MINOR)/site-packages -maxdepth 4 -type d -name pkgconfig 2>/dev/null | sort | paste -sd: -)

# Cross-file fragment pointing meson's python module at the crossenv
# cross-python. Without it meson resolves the build-machine (host) python,
# whose headers break 32-bit cross builds (LONG_BIT mismatch, e.g. scipy).
# Not added to tc_vars.meson-cross: that file is the base for per-package
# cross-files, which already declare 'python' when MESON_PYTHON is set.
MESON_PYTHON_CROSS_FILE = $(WORK_DIR)/tc_vars.meson-python
MESON_PYTHON_CROSS_FILE_CMD = printf "[binaries]\npython = '$(CROSSENV_PATH)/cross/bin/python3'\n" > $(MESON_PYTHON_CROSS_FILE)

include $(BASEDIR)/mk/spksrc.common/patch-files.mk

# Optional sdist patch directories for crossenv wheels:
#   WHEELS_PATCH_DIR_<wheel> = /path/to/patches
# The same ARCH/TCVERSION/GCC subdirectories as package patches are selected.
# Patches apply to wheelhouse source builds and target wheel compiles, not to
# build-side wheels, and are applied with -p0 via patch-sdist.sh.
wheel_patch_files = $(foreach d,$(WHEELS_PATCH_DIR_$(1)),$(call patch_files,$(d)))

### python wheel requirement processing
include ../../mk/spksrc.wheel/requirement.mk

##### rust specific configurations
include ../../mk/spksrc.cross/env-rust.mk

# fallback by default to native/python*
PIP ?= pip

# System default pip outside from build environment
PIP_SYSTEM = $(shell which pip)

# System default pip outside from build environment
PIP_NATIVE = $(BASEDIR)/native/$(or $(PYTHON_PACKAGE),$(SPK_NAME))/work-native/install/usr/local/bin/pip

# Why ask for the same thing twice? Always cache downloads
PIP_CACHE_OPT ?= --find-links $(PIP_DISTRIB_DIR) --cache-dir $(PIP_CACHE_DIR)
PIP_BASIC_OPT ?= --no-color --disable-pip-version-check
PIP_WHEEL_ARGS = wheel $(PIP_BASIC_OPT) --no-binary :all: $(PIP_CACHE_OPT) --no-deps --wheel-dir $(WHEELHOUSE)

# Adding --no-index only for crossenv
# to force using localy downloaded version
PIP_WHEEL_ARGS_CROSSENV = $(PIP_WHEEL_ARGS) --no-index

# BROKEN: https://github.com/pypa/pip/issues/1884
# Current implementation is a work-around for the
# lack of proper source download support from pip
PIP_DOWNLOAD_ARGS = download --no-index --find-links $(PIP_DISTRIB_DIR) --disable-pip-version-check --no-binary :all: --no-deps --dest $(PIP_DISTRIB_DIR) --no-build-isolation --exists-action w

###

# set PYTHON_*_PREFIX if unset
ifeq ($(strip $(PYTHON_STAGING_INSTALL_PREFIX)),)
PYTHON_STAGING_INSTALL_PREFIX = $(STAGING_INSTALL_PREFIX)
PYTHON_INSTALL_PREFIX = $(INSTALL_PREFIX)
endif

# Bundle the pure-python wheels and install offline (--no-index)
ifeq ($(strip $(WHEELS_OFFLINE)),)
WHEELS_OFFLINE = FALSE
WHEELS_2_DOWNLOAD = $(patsubst %$(WHEELS_PURE_PYTHON),,$(WHEELS))
else
WHEELS_2_DOWNLOAD = $(WHEELS)
endif

ifeq ($(strip $(WHEELS_DEFAULT)),)
WHEELS_DEFAULT = requirements.txt
endif
ifeq ($(strip $(WHEELS_LIMITED_API)),)
WHEELS_LIMITED_API = requirements-abi3.txt
endif
ifeq ($(strip $(WHEELS_PURE_PYTHON)),)
WHEELS_PURE_PYTHON = requirements-pure.txt
endif
ifeq ($(strip $(WHEELS_CROSS_COMPILE)),)
WHEELS_CROSS_COMPILE = requirements-cross.txt
endif
ifeq ($(strip $(WHEELS_CROSSENV_COMPILE)),)
WHEELS_CROSSENV_COMPILE = requirements-crossenv.txt
endif

ifeq ($(strip $(WHEEL_DEFAULT_PREFIX)),)
# If no ARCH then pure by default
# unless called using download-wheels
ifeq ($(MAKECMDGOALS),download-wheels)
WHEEL_DEFAULT_PREFIX = crossenv
else ifeq ($(strip $(ARCH)),)
WHEEL_DEFAULT_PREFIX = pure
else
WHEEL_DEFAULT_PREFIX = crossenv
endif
endif

ifeq ($(strip $(WHEEL_DEFAULT_PREFIX)),pure)
WHEELS_DEFAULT_REQUIREMENT = $(WHEELS_PURE_PYTHON)
else
WHEELS_DEFAULT_REQUIREMENT = $(WHEELS_CROSSENV_COMPILE)
endif

# For generating abi3 wheels with limited
# python API (e.g cp37 = Python 3.7)
ifeq ($(strip $(PYTHON_LIMITED_API)),)
PYTHON_LIMITED_API = cp37
endif

#
# Define _PYTHON_HOST_PLATFORM so wheel
# prefix in file naming matches 'uname -m'
#
ifeq ($(findstring $(ARCH),$(ARMv5_ARCHS)),$(ARCH))
PYTHON_ARCH = armv5tel
endif

ifeq ($(findstring $(ARCH),$(ARMv7_ARCHS) $(ARMv7L_ARCHS)),$(ARCH))
PYTHON_ARCH = armv7l
endif

ifeq ($(findstring $(ARCH),$(ARMv8_ARCHS)),$(ARCH))
PYTHON_ARCH = aarch64
endif

ifeq ($(findstring $(ARCH),$(PPC_ARCHS)),$(ARCH))
PYTHON_ARCH = ppc
endif

ifeq ($(findstring $(ARCH),$(x64_ARCHS)),$(ARCH))
PYTHON_ARCH = x86_64
endif

ifeq ($(findstring $(ARCH),$(i686_ARCHS)),$(ARCH))
PYTHON_ARCH = i686
endif
