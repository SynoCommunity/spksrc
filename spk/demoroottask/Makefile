SPK_NAME = demoroottask
SPK_VERS = 1.0
SPK_REV = 1
SPK_ICON = src/demoroottask.png

override ARCH=noarch

# The root scheduled task is a DSM 7 feature: below it a package already runs as root
REQUIRED_MIN_DSM = 7.0

MAINTAINER = SynoCommunity
DESCRIPTION = Demonstration package for a root scheduled task created by the installation wizard (ROOT_SCHEDULED_TASK). At each boot, and once at installation, the task appends a line to $(INSTALL_PREFIX_VAR)/root-task.log and shows a DSM notification. Run demoroottask-status to read the log. The uninstall wizard deletes the task.
DISPLAY_NAME = Demo Root Task
CHANGELOG = "Initial package release."
LICENSE = GPLv2

SERVICE_USER = auto
STARTABLE = no

ROOT_SCHEDULED_TASK = src/demoroottask-boot.sh
ROOT_SCHEDULED_TASK_DESC = at each boot it appends a line to the package log and shows a DSM notification

SPK_COMMANDS = bin/demoroottask-status

# No sources: nothing to copy, the status command is installed below
COPY_TARGET = nop
POST_STRIP_TARGET = demoroottask_extra_install

include ../../mk/spksrc.spk.mk

.PHONY: demoroottask_extra_install
demoroottask_extra_install:
	@install -d -m 755 $(STAGING_DIR)/bin
	@install -m 755 src/demoroottask-status $(STAGING_DIR)/bin/demoroottask-status
