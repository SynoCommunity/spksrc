###############################################################################
# spksrc.common/macros/runlog.mk
#
# Running a recipe's command under logging.
###############################################################################

# Colours asked for: FORCE_COLOR, unless NO_COLOR (no-color.org) is set too. For what does not
# read them itself, cargo (CARGO_TERM_COLOR) and pip (--no-color): without colours otherwise.
_FORCE_COLOR = $(if $(NO_COLOR),,$(FORCE_COLOR))
_CARGO_COLOR = $(if $(_FORCE_COLOR),always,never)

# What a log's copy goes through: no carriage returns nor cursor moves (pip's progress), and
# no colours unless asked for. The screen's copy is left as it is. _LOG_COLOURS has its own
# variable: its unpaired parenthesis would end the $(if ...) early.
_LOG_COLOURS = s/\x1B(\[[0-9;]*m|[(]B)//g;
_log_filter  = sed -r "$(if $(_FORCE_COLOR),,$(_LOG_COLOURS)) s/\x1B\[[?]?[0-9;]*[A-Za-ln-z]//g; s/\r//g"

# Copy stdin to the screen and append it, filtered, to log $(1). Needs bash.
_log_tee = tee >($(_log_filter) >> "$(1)")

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
    LOGGING_ENABLED=1 script -q -e -c "$(1)" /dev/null \
        | $(call _log_tee,$(2)) ; \
else \
    $(1) ; \
fi
endef

# Macro: run a make goal of this Makefile, logged
#
#   $(call RUNLOG,install)
#
# The goal-shaped facade over _runlog: builds the make command itself, writes to
# DEFAULT_LOG, and reports the failure. bash -o pipefail rather than `set -o pipefail`
# because these call sites keep the default /bin/sh -e as their SHELL.
define RUNLOG
@bash -o pipefail -c '$(call _runlog,$(MAKE) -f $(firstword $(MAKEFILE_LIST)) $(1),$(DEFAULT_LOG))' || { \
    $(MSG) $$(printf "%s MAKELEVEL: %02d, PARALLEL_MAKE: %s, ARCH: %s, NAME: %s - FAILED\n" \
        "$$(date +%Y%m%d-%H%M%S)" $(MAKELEVEL) "$(PARALLEL_MAKE)" "$(ARCH)-$(TCVERSION)" "$(1)") \
        | tee --append $(STATUS_LOG) ; \
    exit 1 ; \
}
endef

# Macro: run a block of commands with a log of its own
#
#   <target>: SHELL:=/bin/bash
#   <target>:
#   	@$(RUNLOG_BLOCK) \
#   	  <command> ; \
#   	  <command> ; \
#   	$(call RUNLOG_BLOCK_END,$(WHEEL_LOG))
#
# For the crossenv and the wheels, whose logs are written beside the build's: unlike RUNLOG,
# under LOGGING_ENABLED too. The recipe fails when the block does.
RUNLOG_BLOCK     = set -o pipefail ; {
RUNLOG_BLOCK_END = } > >($(call _log_tee,$(1))) 2>&1
