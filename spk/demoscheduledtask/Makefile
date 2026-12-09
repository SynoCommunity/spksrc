SPK_NAME = demoscheduledtask
SPK_VERS = 1.0
SPK_REV = 1
SPK_ICON = src/demoscheduledtask.png

override ARCH=noarch

# A scheduled task created by the wizards is a DSM 7 feature
REQUIRED_MIN_DSM = 7.0

MAINTAINER = SynoCommunity
DESCRIPTION = Demonstration package for a Task Scheduler task created by the installation wizard (SCHEDULED_TASK). At each boot, and once at installation, the task appends a line saying who ran it to $(INSTALL_PREFIX_VAR)/scheduled-task.log and shows a DSM notification. Run demoscheduledtask-status to read the log. The uninstall wizard deletes the task.
DISPLAY_NAME = Demo Scheduled Task
CHANGELOG = "Initial package release."
LICENSE = GPLv2

SERVICE_USER = auto
STARTABLE = no

# Run by the package user; build with SCHEDULED_TASK_USER=root for a root task
SCHEDULED_TASK = src/demoscheduledtask-task.sh
SCHEDULED_TASK_DESC = it appends a line saying who ran it to the package log and shows a DSM notification

SPK_COMMANDS = bin/demoscheduledtask-status

# No sources: nothing to copy, the status command is installed below
COPY_TARGET = nop
POST_STRIP_TARGET = demoscheduledtask_extra_install

include ../../mk/spksrc.spk.mk

.PHONY: demoscheduledtask_extra_install
demoscheduledtask_extra_install:
	@install -d -m 755 $(STAGING_DIR)/bin
	@install -m 755 src/demoscheduledtask-status $(STAGING_DIR)/bin/demoscheduledtask-status
