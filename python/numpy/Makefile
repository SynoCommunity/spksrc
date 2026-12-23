PKG_NAME = numpy-virtual

include ../../mk/spksrc.common.mk

# numpy 2.2 is used by Python 3.10/3.11; newer Python uses numpy-latest.
ifneq ($(filter %310 %311,$(PYTHON_PACKAGE)),)
DEPENDS += python/numpy-2.2
else
DEPENDS += python/numpy-latest
endif

include ../../mk/spksrc.cross-virtual.mk
