PKG_NAME = soxr
PKG_VERS = 1.2.0
PKG_EXT = tar.gz
PKG_DIST_NAME = $(PKG_NAME)-$(PKG_VERS).$(PKG_EXT)
PKG_DIST_SITE = https://files.pythonhosted.org/packages/source/s/soxr
PKG_DIR = $(PKG_NAME)-$(PKG_VERS)

HOMEPAGE = https://github.com/dofuuz/python-soxr
COMMENT  = High quality, one-dimensional sample-rate conversion library for Python.
LICENSE  = LGPL-2.1-or-later

DEPENDS = python/numpy

# GCC 8.5 cannot deduce the return types used by soxr 1.2.0's nanobind
# bindings. 001-gcc8-explicit-return-types.patch adds explicit return types
# (and uses nanobind's internal ndarray_object for CSoxr::process) so the
# wheel builds with the DSM 7.1 toolchain. Remove it once the package requires
# a newer GCC.
include ../../mk/spksrc.python-wheel.mk
