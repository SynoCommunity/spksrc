SPK_NAME = tvheadend
SPK_SHORT_VERS = 4.3
SPK_GIT_HASH = 2cfdada7
SPK_GIT_DATE = 20261224
SPK_VERS = $(SPK_SHORT_VERS).$(SPK_GIT_DATE)
TVH_VERS = $(SPK_SHORT_VERS)~$(SPK_GIT_HASH)
SPK_REV = 53
SPK_ICON = src/tvheadend.png
DSM_UI_DIR = app

# Include common.mk first to get ARCH definitions
include ../../mk/spksrc.common.mk

# ffmpeg8 needs gcc >= 4.9, ffmpeg4 declares none
ifeq ($(call version_lt,$(TC_GCC),4.9),1)
FFMPEG_PACKAGE = ffmpeg4
else
FFMPEG_PACKAGE = ffmpeg8
endif

# python314 needs gcc >= 4.8, python311 declares none
ifeq ($(call version_lt,$(TC_GCC),4.8),1)
PYTHON_PACKAGE = python311
else
PYTHON_PACKAGE = python314
endif

#GCC_DEBUG_INFO := 1

MAINTAINER = th0ma7
DESCRIPTION = Tvheadend is a TV streaming server and recorder for Linux, FreeBSD and Android supporting DVB-S, DVB-S2, DVB-C, DVB-T, ATSC, ISDB-T, IPTV, SAT IP and HDHomeRun as input sources. Tvheadend offers HTTP, HTSP and SAT IP streaming.
DESCRIPTION_FRE = Tvheadend est un serveur de streaming et enregistreur TV pour Linux, FreeBSD et Android prenant en charge DVB-S, DVB-S2, DVB-C, DVB-T, ATSC, ISDB-T, IPTV, SAT IP et HDHomeRun comme sources d\'entrée. Tvheadend offre le streaming HTTP, HTSP et SAT IP.
DISPLAY_NAME = Tvheadend
STARTABLE = yes
CHANGELOG  = "1. Update to latest git version 2cfdada7 of December 24th 2026<br/>"
CHANGELOG += "2. Experimental migration to ffmpeg 8.1 with hardware transcoding \(TVH-\#2117\)<br/>"
CHANGELOG += "3. Experimental shared channel cache: record from cache, HTSP timeshift and keep tuned channels \(TVH-\#2249\)<br/>"
CHANGELOG += "4. Add tv_postremove_cleanup.sh post-remove command to delete comskip and scene marker files<br/>"
CHANGELOG += "5. Intel Quick Sync Video (QSV) with MediaSDK or oneVPL, on DSM 6 too<br/>"
CHANGELOG += "6. Fix the FFmpeg 4 dependency on the archs that use it (toolchains older than gcc 4.9: ARMv5, hi3535, ...): the package is ffmpeg, not ffmpeg4 \(\#7719\)<br/>"
CHANGELOG += "7. Shared channel cache: fixes from a code review of TVH-\#2249, including a cache recording surviving a lost signal, timeshift on audio-only services, budgets shared fairly between the caches -- what a slow channel's cache does not need going to the others --, the newest part of a cache kept in RAM in front of the disk, and settings followed as they change<br/>"
CHANGELOG += "8. Web interface: state of the shared channel caches on the Home page, in a Status > Caches tab and beside Status > Subscriptions, drawn by use or by cache<br/>"
CHANGELOG += "9. Shared channel cache: a seek no longer sends the client an unchanged stream start, which made Kodi reopen its decoders on every skip of a fast-forward<br/>"
LICENSE = GPL v3

CONF_DIR = src/conf/

# 'auto' reserved value grabs SPK_NAME
SERVICE_USER = auto
# Debug builds (GCC_DEBUG_INFO=1) ship a start-up script with an optional gdb
# crash-backtrace mode (toggle at runtime: touch ${SYNOPKG_PKGVAR}/gdb-debug.flag);
# release builds get the plain start-up script.
ifeq ($(strip $(GCC_DEBUG_INFO)),1)
SERVICE_SETUP = src/service-setup-dbg.sh
else
SERVICE_SETUP = src/service-setup.sh
endif

# Service configuration
SERVICE_PORT = 9981
SERVICE_PORT_TITLE = Tvheadend (HTTP)

# Admin link
ADMIN_PORT = ${SERVICE_PORT}

# PPC archs except qoriq are not supported
#    https://tvheadend.org/issues/5060
# ffmpeg8 needs C11 -- gcc 4.9 or newer

DEPENDS  = cross/tvheadend
DEPENDS += cross/dtv-scan-tables
DEPENDS += cross/docker-tvheadend

WHEELS += src/requirements-pure.txt

# Export version to the build where version
# script gets patched accordingly by:
# 000-fix-version.patch from cross/tvheadend
export TVH_VERS

POST_SERVICE_TARGET = tvh_post_service
POST_STRIP_TARGET = tvh_extra_install

include ../../mk/spksrc.spk-meta.mk

# Post-remove command deleting the comskip and scene marker files left next
# to a removed recording
.PHONY: tvh_extra_install
tvh_extra_install:
	install -m 755 -d $(STAGING_DIR)/bin
	install -m 755 src/tv_postremove_cleanup.sh $(STAGING_DIR)/bin/tv_postremove_cleanup.sh

.PHONY: tvh_post_service
# The installed package name, not the spk directory: spk/ffmpeg4 installs as "ffmpeg".
tvh_post_service:
	sed -i -e 's/_PYTHON_PACKAGE_/$(PYTHON_PACKAGE)/g' \
	       -e 's/_FFMPEG_PACKAGE_/$(or $(FFMPEG_SPK_NAME),$(FFMPEG_PACKAGE))/g' \
	           $(WORK_DIR)/scripts/service-setup
