SPK_NAME = demoscheduledtask
SPK_VERS = 1.0
SPK_REV = 1
SPK_ICON = src/demoscheduledtask.png

override ARCH=noarch

# Scheduled tasks created by the wizards: DSM 6 and later
REQUIRED_MIN_DSM = 6.0

MAINTAINER = SynoCommunity
DESCRIPTION = Demonstration package for Task Scheduler tasks created by the installation wizard (SCHEDULED_TASK_BOOTUP, SCHEDULED_TASK_SHUTDOWN, SCHEDULED_TASK_POSTINSTALL), run by root like an init.d script: start at each boot and once at installation, stop at each shutdown and before uninstallation, and one post-install task after the package is installed. Each appends a line saying what ran and as whom to /var/log/packages/demoscheduledtask.log, which stays after an uninstall, and shows a DSM notification. Run demoscheduledtask-status to read the log. The uninstall wizard deletes the tasks.
DISPLAY_NAME = Demo Scheduled Task
CHANGELOG = "Initial package release."
LICENSE = GPLv2
# A license to accept, and wizards in English and French: the scheduled task step goes
# after the package's own steps
LICENSE_FILE = src/LICENSE
WIZARDS_DIR = src/wizard/

SERVICE_USER = auto
STARTABLE = no

# Run by root (SCHEDULED_TASK_USER defaults to root), like an init.d script
SCHEDULED_TASK_BOOTUP = src/demoscheduledtask.sh start
SCHEDULED_TASK_SHUTDOWN = src/demoscheduledtask.sh stop
# One-time root task after the package files are installed
SCHEDULED_TASK_POSTINSTALL = src/demoscheduledtask.sh postinstall
SCHEDULED_TASK_DESC = Each appends a line saying what ran and as whom to /var/log/packages/demoscheduledtask.log, and shows a DSM notification
SCHEDULED_TASK_DESC_FRE = Chacune ajoute à /var/log/packages/demoscheduledtask.log une ligne qui dit ce qui a tourné et sous quel compte, et affiche une notification DSM

SPK_COMMANDS = bin/demoscheduledtask-status

# No sources: nothing to copy, the status command is installed below
COPY_TARGET = nop
POST_STRIP_TARGET = demoscheduledtask_extra_install

include ../../mk/spksrc.spk.mk

.PHONY: demoscheduledtask_extra_install
demoscheduledtask_extra_install:
	@install -d -m 755 $(STAGING_DIR)/bin
	@install -m 755 src/demoscheduledtask-status $(STAGING_DIR)/bin/demoscheduledtask-status
