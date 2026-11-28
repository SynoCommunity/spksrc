PKG_NAME = busybox
PKG_VERS = 1.38.0
PKG_EXT = tar.bz2
PKG_DIST_NAME = $(PKG_NAME)-$(PKG_VERS).$(PKG_EXT)
PKG_DIST_SITE = https://busybox.net/downloads
PKG_DIR = $(PKG_NAME)-$(PKG_VERS)

DEPENDS =

HOMEPAGE = https://busybox.net
COMMENT  = Fairly comprehensive set of programs needed to run a Linux system.
LICENSE  = GPL

CONFIGURE_TARGET = busybox_configure
INSTALL_TARGET = busybox_install

ENV += CROSS_COMPILE=$(TC_PATH)$(TC_PREFIX)

include ../../mk/spksrc.cross-cc.mk

# kbuild sets CC and the binutils from CROSS_COMPILE in its own Makefile, over the
# environment: name each one on the make line, as the overlays resolve them. Its partial
# links (ld -r) get only the -L of LDFLAGS: the rest are gcc options (the overlay's -B) or
# libraries (-lrt below glibc 2.17), which the final link through CC still receives.
COMPILE_ARGS = CC="$(call tc,gcc)" LD="$(call tc,ld)" AS="$(call tc,as)" AR="$(call tc,ar)" \
               NM="$(call tc,nm)" STRIP="$(call tc,strip)" OBJCOPY="$(call tc,objcopy)" \
               OBJDUMP="$(call tc,objdump)" ld_flags="$(filter -L%,$(LDFLAGS))"

# The SHA instructions of x86 are unknown to the assembler of toolchains with gcc
# older than 4.9 (DSM 5.2)
ifeq ($(call version_lt,$(TC_GCC),4.9),1)
NO_SHA_HWACCEL = 1
endif

# WARNING: without BUSYBOX_CONFIG definitions, the build does not work
# Activate at least one config to build in cross/busybox
#BUSYBOX_CONFIG = procutils

.PHONY: busybox_configure
busybox_configure:
	@$(MSG) "Configure for busybox config: $(BUSYBOX_CONFIG)"
	cp spksrc_defconfig $(WORK_DIR)/$(PKG_DIR)/configs/spksrc_defconfig
	@$(if $(NO_SHA_HWACCEL),sed -r -e "s/^CONFIG_SHA(1|256)_HWACCEL=y$$/# CONFIG_SHA\1_HWACCEL is not set/" -i $(WORK_DIR)/$(PKG_DIR)/configs/spksrc_defconfig)
	cat $(addprefix configs/, $(BUSYBOX_CONFIG)) | while IFS== read option value; do \
	  sed -r -e "s/^(# )?$$option\s.*$$/$$option=$$value/" -i $(WORK_DIR)/$(PKG_DIR)/configs/spksrc_defconfig ; \
	done
	$(RUN) $(MAKE) spksrc_defconfig

.PHONY: busybox_install
busybox_install:
	@$(MSG) Install busybox binary
	install -m 755 -d $(STAGING_INSTALL_PREFIX)/bin
	install -m 755 $(WORK_DIR)/$(PKG_DIR)/busybox $(STAGING_INSTALL_PREFIX)/bin
