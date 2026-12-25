SPK_NAME = dsm-dark-mode
SPK_VERS = 1.0.12
SPK_REV = 2
SPK_ICON = src/dsm-dark-mode.png

DEPENDS = cross/dsm-dark-mode

# Python and shell scripts only (curl and python3 from DSM, on DSM 6 python 2.7)
override ARCH = noarch

REQUIRED_MIN_DSM = 6.1
# Not for SRM: the package themes the DSM desktop.
REQUIRED_MIN_SRM = 3.0

MAINTAINER = SoulInfernoDE
DISPLAY_NAME = Dark Mode for DSM
# DESCRIPTION_<LANG> is passed to an unquoted echo: ' ( ) need a backslash.
DESCRIPTION = Dark theme for the DSM desktop: login page, desktop, Control Panel, Package Center, File Station, Storage Manager, Resource Monitor and other built-in apps. Follows the dark mode of your operating system or can be set per user from the taskbar. The theme is generated on the NAS from DSM's own stylesheets, so it adapts to DSM and package updates by itself. Runs without root.
DESCRIPTION_GER = Dunkles Design für den DSM-Desktop: Anmeldeseite, Desktop, Systemsteuerung, Paket-Zentrum, File Station, Speicher-Manager, Ressourcen-Monitor und weitere integrierte Apps. Folgt dem Dunkelmodus Ihres Betriebssystems oder lässt sich pro Benutzer über die Taskleiste einstellen. Das Design wird auf dem NAS aus den Stylesheets von DSM erzeugt und passt sich so DSM- und Paket-Updates selbst an. Läuft ohne Root.
CHANGELOG = "Update to 1.0.12: buttons and small icons are easier to see, the look of the buttons can be chosen on DSM 7, a notification shows the progress of the first theme build, the menu can show the log. Add support for DSM 7.1 and a package for DSM 6.2.4."

HOMEPAGE = https://github.com/SoulInfernoDE/synology-dsm-dark-mode
SUPPORTURL = https://docs.synocommunity.com/packages/dsm-dark-mode/
LICENSE  = GPL-3.0
LICENSE_FILE = $(WORK_DIR)/synology-dsm-dark-mode-$(SPK_VERS)/LICENSE

# No daemon: src/service-start-stop.sh rebuilds the theme in the background on
# start and keeps the package state in a flag file. DSM starts the desktop part
# only while the package runs.
SSS_SCRIPT = src/service-start-stop.sh
SERVICE_USER = auto

# DSM desktop integration: ui/config declares a hidden app that DSM starts
# after login (taskbar button), ui/style.css is linked into every page.
DSM_UI_DIR = ui
DSM_APP_NAME = SYNO.SDS.DarkMode.Instance

# The package from the GitHub releases (package name DarkMode) themes the same
# pages; only one of them may be installed.
SPK_CONFLICT = DarkMode

include ../../mk/spksrc.common.mk

# The theme depends on the stylesheets and scripts of the DSM desktop, so the
# package is not offered for versions older than those it was tested on: DSM
# 6.2.4 and 7.1. The framework defaults (6.1 and 7.0) would allow them.
ifeq ($(call version_ge, ${TCVERSION}, 7.0),1)
OS_MIN_VER = 7.1-42661
else
OS_MIN_VER = 6.2.4-25556
endif

include ../../mk/spksrc.spk.mk
