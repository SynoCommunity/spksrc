PKG_NAME = scipy
# Version >= 1.14.x requires gcc>=9.1 -> DSM-7.2+
# Or using patch to enforce lower minimal gcc-8.5
PKG_VERS = 1.17.1
PKG_EXT = tar.gz
PKG_DIST_NAME = $(PKG_NAME)-$(PKG_VERS).$(PKG_EXT)
PKG_DIST_SITE = https://files.pythonhosted.org/packages/source/s/scipy
PKG_DIR = $(PKG_NAME)-$(PKG_VERS)

HOMEPAGE = https://scipy.org/
COMMENT  = SciPy provides algorithms for optimization, integration, interpolation, eigenvalue problems, algebraic equations, differential equations, statistics and many other classes of problems.
LICENSE  = 3-Clause BSD license

# Documentation:  https://docs.scipy.org/doc/scipy/building/cross_compilation.html

# meson.build asks for gcc >= 9.1 and 001-define-min-gcc-85.patch lowers that to
# 8.5, which is what it then errors below: "SciPy requires GCC >= 8.5".
MIN_GCC_VERSION = 8.5

OPTIONAL_DEPENDS  = python/numpy
OPTIONAL_DEPENDS += python/numpy-latest

DEPENDS += cross/openblas
# On older python 3.11 keep using numpy 2.2.x
# Python 3.10 is no longer supported 
ifneq ($(filter %311,$(PYTHON_PACKAGE)),)
DEPENDS += python/numpy
else
DEPENDS += python/numpy-latest
endif

CONFIGURE_ARGS  = --cross-file=$(WORK_DIR)/$(PKG_DIR)/scipy.meson

include ../../mk/spksrc.common.mk
# Below glibc 2.18, <inttypes.h> gives C++ its PRI* macros only with __STDC_FORMAT_MACROS.
ifeq ($(call version_lt, $(TC_GLIBC), 2.18),1)
ADDITIONAL_CPPFLAGS += -D__STDC_FORMAT_MACROS
endif

POST_CONFIGURE_TARGET = scipy_post_configure

include ../../mk/spksrc.python-wheel-meson.mk

.PHONY: scipy_post_configure
scipy_post_configure:
	$(foreach e,$(shell cat $(CROSSENV_WHEEL_PATH)/build/python-cc.mk),$(eval $(e)))
	@echo "[properties]" > $(WORK_DIR)/$(PKG_DIR)/scipy.meson
	@echo "numpy-include-dir = '$(CROSSENV_PATH)/cross/$(PYTHON_LIB_DIR)/site-packages/numpy/_core/include'" >>  $(WORK_DIR)/$(PKG_DIR)/scipy.meson
	@echo "pythran-include-dir = '$(CROSSENV_PATH)/build/$(PYTHON_LIB_DIR)/site-packages/pythran'" >>  $(WORK_DIR)/$(PKG_DIR)/scipy.meson
	@echo "build-python-path = '$(CROSSENV_PATH)/bin/build-python'" >>  $(WORK_DIR)/$(PKG_DIR)/scipy.meson
	@echo "build-python-version = '$(PYTHON_VERSION)'" >>  $(WORK_DIR)/$(PKG_DIR)/scipy.meson
	@echo "host-python-path = '$(CROSSENV_PATH)/bin/cross-python'" >>  $(WORK_DIR)/$(PKG_DIR)/scipy.meson
	@echo "host-python-version = '$(PYTHON_VERSION)'" >>  $(WORK_DIR)/$(PKG_DIR)/scipy.meson
