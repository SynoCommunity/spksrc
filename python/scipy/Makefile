PKG_NAME = scipy-virtual

include ../../mk/spksrc.common.mk

# SciPy 1.18 requires Python >=3.12; Python 3.11 uses the 1.17 branch.
ifneq ($(filter %311,$(PYTHON_PACKAGE)),)
DEPENDS += python/scipy-1.17
else
DEPENDS += python/scipy-latest
endif

include ../../mk/spksrc.cross-virtual.mk
