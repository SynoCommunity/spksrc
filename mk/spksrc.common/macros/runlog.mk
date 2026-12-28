###############################################################################
# spksrc.common/macros/runlog.mk
#
# Running a recipe's command under logging.
###############################################################################

# Colours in a build:
#   by default    the screen shows what the tools print, the logs have none
#   FORCE_COLOR   exported to the tools, and the logs keep them
#   NO_COLOR      exported to the tools, and none on the screen either: gcc ignores it
# logs.mk exports the one that is set.
#
# A log never has carriage returns, cursor moves nor links (gcc's, around a warning's name).
# The two filters have their own variables: an unpaired parenthesis would end $(if ...) early.
_SED_COLOURS = s/\x1B(\[[0-9;]*[mK]|[(]B)//g;
_SED_LINKS   = s/\x1B\][^\x07\x1B]*(\x07|\x1B.)//g;
_log_filter  = sed -r "$(if $(FORCE_COLOR),,$(_SED_COLOURS)) $(_SED_LINKS) s/\x1B\[[?]?[0-9;]*[A-Za-ln-z]//g; s/\r//g"
_no_color    = sed -u -r "$(_SED_COLOURS) $(_SED_LINKS)" |

# cargo's own variable, which the framework sets
_CARGO_COLOR = $(if $(FORCE_COLOR),always,never)

# Copy stdin to the screen and append it, filtered, to log $(1), or to several. Needs bash.
_log_tee = $(if $(NO_COLOR),$(_no_color)) tee >($(_log_filter) | tee --append $(1) >/dev/null)

# Macro: run a command, teeing its output into a log
#
#   @set -o pipefail ; $(call _runlog,$(MAKE) build-$*,build-$*.log) ; status=$$? ; ...
#
# Run $(1) under script(1) and tee everything into $(2), as a SHELL FRAGMENT usable
# inside a larger recipe line -- unlike RUNLOG it neither prefixes @ nor exits on
# failure, so the caller keeps its own status handling.
#
# script gives the command a pty, so its stdout AND stderr are teed: that is what puts a
# parse-time $(error), and make's own "*** ... Stop.", in the log. Setting LOGGING_ENABLED
# for the child makes this the only teeing level, so the inner RUNLOG stages take
# their pass-through branch and nothing is written twice.
define _runlog
if [ -z "$$LOGGING_ENABLED" ]; then \
    LOGGING_ENABLED=1 script -q -e -E never -c "$(1)" /dev/null \
        | $(call _log_tee,$(2)) ; \
else \
    $(1) ; \
fi
endef

# Macro: a line of status-build.log, on the screen too
#
#   $(call STATUS,<arch>,<name>)
#   $(call STATUS,<arch>,<name>,[BEGIN])
#
# Every status line goes through it, so that they all read alike. No single quote in it:
# kernel-depend is a bash -c '...'.
STATUS = $(MSG) "$$(printf "%s MAKELEVEL: %02d, PARALLEL_MAKE: %s, ARCH: %s, NAME: %s" \
           "$$(date +%Y%m%d-%H%M%S)" $(MAKELEVEL) "$(PARALLEL_MAKE)" "$(1)" "$(2)$(if $(3), $(3))")" \
         | tee --append $(STATUS_LOG)

# Macro: run a make goal of this Makefile, logged
#
#   $(call RUNLOG,install)
#   $(call RUNLOG,ARCH=<arch> TCVERSION=<vers> $@,build-$*.log)
#
# The second form is for a <goal>-<arch> typed by hand, where ARCH is not set yet: the goal
# runs itself again, logged, and does its work once LOGGING_ENABLED is there.
#
# The goal-shaped facade over _runlog: builds the make command itself, writes to
# DEFAULT_LOG or to the log given, and reports the failure. bash -o pipefail rather than
# `set -o pipefail` because these call sites keep the default /bin/sh -e as their SHELL.
define RUNLOG
@bash -o pipefail -c '$(call _runlog,$(MAKE) -f $(firstword $(MAKEFILE_LIST)) $(1),$(or $(2),$(DEFAULT_LOG)))' || { \
    $(call STATUS,$(ARCH)-$(TCVERSION),$(lastword $(1)),[FAILED]) ; \
    exit 1 ; \
}
endef

# Macro: run a block of commands with a log of its own
#
#   <target>: SHELL:=/bin/bash
#   <target>:
#   	@$(RUNLOG_BEGIN) \
#   	  <command> ; \
#   	  <command> ; \
#   	$(call RUNLOG_END,$(WHEEL_LOG))
#
# For the crossenv and the wheels, whose logs are written apart from the build's: unlike RUNLOG,
# under LOGGING_ENABLED too. The recipe fails when the block does.
RUNLOG_BEGIN = set -o pipefail ; {
RUNLOG_END   = } > >(mkdir -p $(dir $(1)) ; $(call _log_tee,$(1))) 2>&1
