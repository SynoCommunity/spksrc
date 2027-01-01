SPK_NAME = njmule
SPK_VERS = 0.11.0
SPK_REV = 1
SPK_ICON = src/njmule.png

DEPENDS = cross/njmule

UNSUPPORTED_ARCHS = $(32bit_ARCHS)
UNSUPPORTED_ARCHS_REASON = njMule targets 64-bit systems only

REQUIRED_MIN_DSM = 7.0

MAINTAINER = SynoCommunity
DESCRIPTION = njMule is an independent, open-source eD2K and Kad 2 file-sharing client written in Rust, wire-compatible with eMule, with a password-protected web interface.
DISPLAY_NAME = njMule
CHANGELOG = "Initial release of njMule 0.11.0."

HOMEPAGE = https://njmule.github.io/njMule/
LICENSE  = GPLv3

STARTABLE = yes
WIZARDS_DIR = src/wizard

SERVICE_USER = auto
SERVICE_WIZARD_SHARENAME = wizard_shared_folder_name
SERVICE_SETUP = src/service-setup.sh
SERVICE_PORT = 4711
SERVICE_PORT_TITLE = njMule Web UI

ADMIN_PORT = $(SERVICE_PORT)

FWPORTS = src/njmule.sc

include ../../mk/spksrc.spk.mk
