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
#  _COLOR         : 1 when make help is coloured, else 0
#  report         : $(call report,<script>,<view>), what prints it, fed $(call report_vars,<names>)
#
#  DEFAULT_LOG    : default build log file
#  CROSSENV_LOG   : cross-environment build log file
#  WHEEL_LOG      : Python wheel build log file
#  STATUS_LOG     : aggregated build status and timing log
#  STATUS_LOGS    : STATUS_LOG, and that of the package the build was started in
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

# Whether make help is coloured, decided once, by the first make of a run, and exported to
# the others: off with NO_COLOR (no-color.org), on with FORCE_COLOR, else on when make's
# stdout is a terminal (it sets MAKE_TERMOUT then) or CI=true (GitHub renders them), off
# when piped or redirected.
ifeq ($(origin _COLOR),undefined)
_COLOR := $(if $(NO_COLOR),0,$(if $(or $(FORCE_COLOR),$(filter true,$(CI)),$(MAKE_TERMOUT)),1,0))
endif
export _COLOR

# make decides, a script prints: spksrc.common/<script>.py, over what report.py shares.
# $(call report_vars,<names>) pipes those variables to it, one VAR line each. -B: no
# __pycache__ under mk/.
report      = python3 -B $(BASEDIR)/mk/spksrc.common/$(1).py $(2)
report_vars = $(foreach v,$(1),printf '%s\n' 'VAR $(v)=$(strip $($(v)))' ;)

ifneq ($(filter toolchain overlay,$(call tree)),)
  DEFAULT_LOG = $(LOG_DIR)/build-$(or $(lastword $(subst -, ,$(TC_NAME))),$(TC_ARCH))-$(TC_VERS).log
else ifeq ($(call tree),toolkit)
  DEFAULT_LOG = $(LOG_DIR)/build-$(or $(lastword $(subst -, ,$(TK_NAME))),$(TK_ARCH))-$(TK_VERS).log
else ifeq ($(call tree),kernel)
  DEFAULT_LOG = $(LOG_DIR)/build-$(KERNEL_ARCH)-$(KERNEL_VERS).log
else
  DEFAULT_LOG = $(LOG_DIR)/build$(or $(ARCH_SUFFIX),-noarch-$(TCVERSION)).log
endif
# The parts of a build, in its work dir; the whole of it and STATUS_LOG stay beside the
# Makefile. One per crossenv and per wheel, a python/ package's named after it; the pure
# wheels, not compiled, share theirs.
CROSSENV_LOG = $(WORK_DIR)/logs/crossenv-$(CROSSENV_WHEEL).log
WHEEL_LOG    = $(WORK_DIR)/logs/wheel-$(if $(filter pure,$(WHEEL_TYPE)),pure,$(or $(WHEEL_NAME),$(PKG_REAL_NAME),$(PKG_NAME))).log
STATUS_LOG   = $(LOG_DIR)/status-build.log

# A status line goes to the package's own STATUS_LOG and to that of the package the build
# was started in, which so shows its prerequisites at work: toolchain, host tools, metas.
# The first make outside the root sets it; _STATUS_ENV carries it through an `env -i`, with
# the overlays this build uses, which an overlay's own make cannot tell.
ifneq ($(CURDIR),$(BASEDIR))
ifeq ($(origin _STATUS_TOP),undefined)
_STATUS_TOP := $(STATUS_LOG)
endif
export _STATUS_TOP
endif
_STATUS_ENV = _STATUS_TOP="$(_STATUS_TOP)" _STATUS_ACTIVE="$(notdir $(_OVERLAYS_ACTIVE))"
STATUS_LOGS = $(sort $(STATUS_LOG) $(_STATUS_TOP))

# Enable stats over parallel build mode
ifneq ($(call is_true,$(PSTAT)),)
# GNU time(1) by path, not by name: under bash "time" is a keyword that rejects -o, and
# the recipes that pipe need bash for pipefail. Empty if absent, which disables PSTAT.
TIME_CMD := $(shell command -v time 2>/dev/null)
PSTAT_TIME = $(TIME_CMD) -o $(STATUS_LOG) --append --quiet
endif
