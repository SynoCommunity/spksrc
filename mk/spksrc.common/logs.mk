###############################################################################
# spksrc.common/logs.mk
#
# Defines logging-related variables and helpers for spksrc builds.
#
# This file:
#  - defines standard build log file locations
#  - provides terminal color escape sequences for log output
#  - enables optional build timing and status logging
#
# Variables:
#  RED            : terminal escape sequence for red text
#  GREEN          : terminal escape sequence for green text
#  NC             : terminal escape sequence to reset formatting
#  _COLOR         : 1 when make help, overlay and check are coloured, else 0
#  REPORT         : the reports' printer, fed $(call report_vars,<names>)
#
#  DEFAULT_LOG    : default build log file
#  CROSSENV_LOG   : cross-environment build log file
#  WHEEL_LOG      : Python wheel build log file
#  NATIVE_LOG     : native tool build log file
#  STATUS_LOG     : aggregated build status and timing log
#
#  PSTAT_TIME     : time(1) wrapper for parallel build statistics
#
# Notes:
#  - Terminal color variables rely on tput(1)
#  - PSTAT_TIME is enabled only when PSTAT is true (1, yes, on, ... -- see is_true)
#
###############################################################################

# Terminal colors
RED=$$(tput setaf 1)
GREEN=$$(tput setaf 2)
NC=$$(tput sgr0)

# Whether make help, overlay and check are coloured, decided once, by the first make of a
# run, before any tee to a log, and exported to the others: off with NO_COLOR
# (no-color.org), on with FORCE_COLOR, else on when make's stdout is a terminal (it sets
# MAKE_TERMOUT then) or CI=true (GitHub renders them), off when piped or redirected.
ifeq ($(origin _COLOR),undefined)
_COLOR := $(if $(NO_COLOR),0,$(if $(or $(FORCE_COLOR),$(filter true,$(CI)),$(MAKE_TERMOUT)),1,0))
endif
export _COLOR

# make help, overlay and check, and the lines an arch build starts with: make decides,
# report.py prints. $(call report_vars,<names>) pipes those variables to it, one VAR line each.
REPORT        = python3 $(BASEDIR)/mk/spksrc.common/report.py
REPORT_TARGET = $(ARCH)-$(TCVERSION)
report_vars   = $(foreach v,$(1),printf '%s\n' 'VAR $(v)=$(strip $($(v)))' ;)

ifneq ($(filter toolchain overlay,$(call tree)),)
  DEFAULT_LOG = $(LOG_DIR)/build-$(or $(lastword $(subst -, ,$(TC_NAME))),$(TC_ARCH))-$(TC_VERS).log
else ifeq ($(call tree),toolkit)
  DEFAULT_LOG = $(LOG_DIR)/build-$(or $(lastword $(subst -, ,$(TK_NAME))),$(TK_ARCH))-$(TK_VERS).log
else ifeq ($(call tree),kernel)
  DEFAULT_LOG = $(LOG_DIR)/build-$(KERNEL_ARCH)-$(KERNEL_VERS).log
else
  DEFAULT_LOG = $(LOG_DIR)/build$(or $(ARCH_SUFFIX),-noarch-$(TCVERSION)).log
endif
CROSSENV_LOG = $(LOG_DIR)/build$(ARCH_SUFFIX)-crossenv.log
WHEEL_LOG    = $(LOG_DIR)/build$(ARCH_SUFFIX)-wheel.log
NATIVE_LOG   = $(LOG_DIR)/build-native-$(PKG_NAME).log
STATUS_LOG   = $(LOG_DIR)/status-build.log

# Enable stats over parallel build mode
ifneq ($(call is_true,$(PSTAT)),)
# GNU time(1) by path, not by name: under bash "time" is a keyword that rejects -o, and
# the recipes that pipe need bash for pipefail. Empty if absent, which disables PSTAT.
TIME_CMD := $(shell command -v time 2>/dev/null)
PSTAT_TIME = $(TIME_CMD) -o $(STATUS_LOG) --append --quiet
endif
