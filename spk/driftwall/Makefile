SPK_NAME = driftwall
SPK_VERS = 1.0.0
SPK_REV = 1
SPK_ICON = src/driftwall.png

DEPENDS = cross/driftwall

# JavaScript and Python (python3 from DSM), no compiled code
override ARCH = noarch

REQUIRED_MIN_DSM = 7.2
# Not for SRM: the package draws on the DSM desktop.
REQUIRED_MIN_SRM = 3.0

MAINTAINER = mkhasson97
DISPLAY_NAME = Driftwall
# DESCRIPTION_<LANG> is passed to an unquoted echo: ' ( ) need a backslash.
DESCRIPTION = Animated wallpapers for the DSM desktop: a sky that follows the real sunrise and sunset of your city, its real weather, a gradient that shows how busy your NAS is, falling code, gradients in your own colors, or your own videos and images from a folder on the NAS. Change it by time of day or shuffle. Wallpapers pause while windows cover them. In English, German and Arabic. Runs without root and changes no DSM system files.
DESCRIPTION_GER = Animierte Hintergründe für den DSM-Desktop: ein Himmel, der dem echten Sonnenauf- und -untergang Ihrer Stadt folgt, ihr echtes Wetter, ein Farbverlauf, der zeigt, wie beschäftigt Ihr NAS ist, fallender Code, Farbverläufe in Ihren eigenen Farben oder eigene Videos und Bilder aus einem Ordner auf dem NAS. Wechselt nach Tageszeit oder zufällig. Hintergründe pausieren, solange Fenster sie verdecken. Auf Englisch, Deutsch und Arabisch. Läuft ohne Root-Rechte und ändert keine DSM-Systemdateien.
CHANGELOG = "Initial SynoCommunity release (Driftwall 1.0.0)."

HOMEPAGE = https://github.com/mkhasson97/driftwall
LICENSE  = GPL-3.0-or-later
LICENSE_FILE = $(WORK_DIR)/driftwall-$(SPK_VERS)/LICENSE

# No daemon: the start-stop-status script only keeps the package state, because DSM
# starts the desktop part (ui/config, autoLaunch) only while the package runs.
SSS_SCRIPT = src/service-start-stop.sh
SERVICE_SETUP = src/service-setup.sh
SERVICE_USER = auto
WIZARDS_DIR = src/wizard/

DSM_UI_DIR = ui
DSM_APP_NAME = SYNO.SDS.Driftwall.Instance

# The package from the developer's own package source (package name Driftwall)
# has the same desktop classes; only one of them may be installed.
SPK_CONFLICT = Driftwall

POST_STRIP_TARGET = driftwall_extra_install

include ../../mk/spksrc.spk.mk

# Browsers load new scripts only when the version in ui/config changes, so it has to
# follow SPK_REV.
.PHONY: driftwall_extra_install
driftwall_extra_install:
	jq '(.[][] | .version) = "$(SPK_VERS)-$(SPK_REV)"' $(STAGING_DIR)/ui/config | sponge $(STAGING_DIR)/ui/config
