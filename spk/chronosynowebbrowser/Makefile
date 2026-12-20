SPK_NAME = chronosynowebbrowser
SPK_VERS = 1.2.3
SPK_REV = 1
SPK_ICON = src/chronosynowebbrowser.png

DEPENDS = cross/chronosynowebbrowser

# Uses the Python 3 shipped with DSM 7, no SRM support
REQUIRED_MIN_DSM = 7.0
REQUIRED_MIN_SRM = 3.0

MAINTAINER = FrenchStratoBoy
DESCRIPTION = Basic web browser to open, from your NAS, the web interfaces of the devices on your local network: router, cameras, printers, UPS and more. Only private network addresses are allowed. The application opens from the DSM main menu and is protected by its own password.
DESCRIPTION_FRE = Navigateur web basique pour ouvrir, depuis le NAS, les interfaces web des appareils du réseau local : box, routeur, caméras, imprimantes, onduleur et autres. Seules les adresses du réseau local sont autorisées. Ouverture depuis le menu principal de DSM, avec un mot de passe propre à cette application.
DISPLAY_NAME = ChronoSynoWebBrowser
CHANGELOG = "Initial SynoCommunity release v1.2.3. Settings, bookmarks and saved passwords of the standalone ChronoSynoWebBrowser package are imported when possible."

HOMEPAGE = https://github.com/FrenchStratoBoy/ChronoSynoWebBrowser
LICENSE = MIT

# DSM UI: launch page served by DSM (/webman/3rdparty/chronosynowebbrowser/launch.html)
DSM_UI_DIR = ui
DSM_UI_CONFIG = src/ui/config

SERVICE_SETUP = src/service-setup.sh
STARTABLE = yes
SERVICE_PORT = 8765
# Custom firewall rule without port forwarding: the app must not be exposed on the Internet
FWPORTS = src/chronosynowebbrowser.sc

WIZARDS_DIR = src/wizard/

# Pure Python and shell package
override ARCH=noarch

include ../../mk/spksrc.spk.mk
