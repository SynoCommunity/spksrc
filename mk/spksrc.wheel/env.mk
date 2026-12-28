###############################################################################
# spksrc.wheel/env.mk
#
# Configuration for python wheel build
#
###############################################################################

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
# No download bars in the logs; exported, for the pip a build runs in turn too
export PIP_PROGRESS_BAR = off
# pip ignores NO_COLOR for its errors
PIP_BASIC_OPT ?= $(if $(NO_COLOR),--no-color) --disable-pip-version-check

# Colours for the screen from the recipes that run pip or build: their output goes to a pipe,
# where these print none by themselves. The logs' filter removes them. Not exported: a
# sub-make would take it for the user's, and keep them in the logs. private: not for cross/.
_WHEEL_COLOR = $(if $(NO_COLOR),,FORCE_COLOR=1)
build_crossenv_target build_python_wheel_target build_meson_python_wheel: private ENV += $(_WHEEL_COLOR)
crossenv-install-% cross-compile-wheel-% pure-build-wheel-%: private ENV += $(_WHEEL_COLOR)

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
