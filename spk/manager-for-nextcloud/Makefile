SPK_NAME = manager-for-nextcloud
SPK_VERS = 0.6.24
SPK_REV = 1
SPK_ICON = src/manager-for-nextcloud.png

DEPENDS = cross/manager-for-nextcloud

REQUIRED_MIN_DSM = 7.2
# Not for SRM: it has neither Web Station nor Container Manager
REQUIRED_MIN_SRM = 3.0

MAINTAINER = SoulInfernoDE
DISPLAY_NAME = Manager for Nextcloud
DESCRIPTION = Sets up, checks and maintains Nextcloud on DSM, with Web Station or in Container Manager. Every finding is explained in plain words and fixed after a preview, with a backup before and an undo afterwards. Guided updates and a check after DSM updates. Independent project, not affiliated with Synology Inc. or Nextcloud GmbH.
DESCRIPTION_GER = Richtet Nextcloud auf DSM ein, prüft und pflegt es, mit Web Station oder im Container Manager. Jeder Befund ist in einfachen Worten erklärt und wird nach einer Vorschau behoben, mit Sicherung davor und Rückgängig danach. Geführte Updates und eine Prüfung nach DSM-Updates. Unabhängiges Projekt, nicht verbunden mit der Synology Inc. oder der Nextcloud GmbH.
CHANGELOG = "Initial SynoCommunity release (Manager for Nextcloud 0.6.24)."

HOMEPAGE = https://github.com/SoulInfernoDE/synology-nextcloud-manager
LICENSE  = GPL-3.0
LICENSE_FILE = $(WORK_DIR)/synology-nextcloud-manager-$(SPK_VERS)/LICENSE

SERVICE_USER = auto
SERVICE_SETUP = src/service-setup.sh
STARTABLE = yes

# DSM desktop application; it is served by DSM itself, so no port of its own
DSM_UI_DIR = ui
DSM_APP_NAME = SYNO.SDS.NCManager.Application

# Uninstall wizard with the option "delete data"
WIZARDS_DIR = src/wizard/

# The package of the upstream releases has the same DSM application and helper
SPK_CONFLICT = NCManager

# Web Station, PHP and web server settings need root. The boot-up task runs the
# program of this package as a helper; its script holds the SHA-256 of that
# program and starts nothing else.
HELPER_TASK = $(notdir $(WORK_DIR))/helper-task.sh
SCHEDULED_TASK_BOOTUP = $(HELPER_TASK) start
SCHEDULED_TASK_DESC = It runs a small helper that changes Web Station, PHP, web server and Nextcloud settings when you ask for it in Manager for Nextcloud
SCHEDULED_TASK_DESC_FRE = Elle lance un petit assistant qui modifie les réglages de Web Station, de PHP, du serveur web et de Nextcloud quand vous le demandez dans Manager for Nextcloud

include ../../mk/spksrc.spk.mk

$(CURDIR)/$(HELPER_TASK): src/helper-task.sh $(STRIP_COOKIE)
	@$(MSG) "Creating the helper task script"
	@sed -e "s/@SHA256@/$$(sha256sum $(STAGING_DIR)/bin/ncmanager | cut -d' ' -f1)/" $< > $@
