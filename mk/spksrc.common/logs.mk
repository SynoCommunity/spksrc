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
#  report         : $(call report,<script>,<view>), what prints it, fed $(call report_vars,<names>)
#
#  DEFAULT_LOG    : default build log file
#  CROSSENV_LOG   : cross-environment build log file
#  WHEEL_LOG      : Python wheel build log file
#  STATUS_LOG     : aggregated build status and timing logs: the package's own, and those of
#                   the packages that asked for it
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
# run, and exported to the others: off with NO_COLOR (no-color.org), on with FORCE_COLOR,
# else on when make's stdout is a terminal (it sets MAKE_TERMOUT then) or CI=true (GitHub
# renders them), off when piped or redirected.
ifeq ($(origin _COLOR),undefined)
_COLOR := $(if $(NO_COLOR),0,$(if $(or $(FORCE_COLOR),$(filter true,$(CI)),$(MAKE_TERMOUT)),1,0))
endif
export _COLOR
# For the tools a build runs: neither by default, else one, NO_COLOR first. No export needed
# in local.mk.
ifneq ($(NO_COLOR),)
export NO_COLOR
override FORCE_COLOR :=
unexport FORCE_COLOR
else ifneq ($(FORCE_COLOR),)
export FORCE_COLOR
endif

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

# Several files at times, tee writes to each: a make that logs in its own directory (host tool,
# toolchain, overlay, meta) receives those of the packages that asked for it, and adds its own, last.
# So the package a build was started in shows its prerequisites at work.
_STATUS_LOG_OWN := $(LOG_DIR)/status-build.log
ifeq ($(filter $(_STATUS_LOG_OWN),$(STATUS_LOG)),)
STATUS_LOG += $(_STATUS_LOG_OWN)
endif
# Not from the repo root, which only orchestrates.
ifneq ($(CURDIR),$(BASEDIR))
export STATUS_LOG
endif
# What an `env -i` hands on: these, the overlays this build uses, which an overlay's own
# make cannot tell, and the colour switches.
_STATUS_ENV = STATUS_LOG="$(STATUS_LOG)" _STATUS_ACTIVE="$(notdir $(_OVERLAYS_ACTIVE))" \
              $(if $(NO_COLOR),NO_COLOR=1) $(if $(FORCE_COLOR),FORCE_COLOR=1)

# Enable stats over parallel build mode
ifneq ($(call is_true,$(PSTAT)),)
# GNU time(1) by path, not by name: under bash "time" is a keyword that rejects -o, and
# the recipes that pipe need bash for pipefail. Empty if absent, which disables PSTAT.
# Looked up here (:=), by sh: in a recipe run by bash, it would find the keyword.
_time_cmd = $(shell command -v time 2>/dev/null)
TIME_CMD := $(call memo,_time_cmd)
PSTAT_TIME = $(TIME_CMD) -o $(_STATUS_LOG_OWN) --append --quiet
endif
