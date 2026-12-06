###############################################################################
# spksrc.rules/check.mk
#
# make check / check-<arch>-<tcvers>: the capability gates an arch fails across the
# dependency tree, in detail. check-brief: the verdict in one line, which an arch build
# starts with (supported.mk). Included by supported.mk.
###############################################################################

# One walk of the tree. The grep is not redundant with the sed inside dependency-unsupported:
# stage0's bootstrap notice is an $(info) from the sub-make's PARSE, outside that pipe.
_gate_walk = DEPENDENCY_WALK=1 $(MAKE) --no-print-directory -s dependency-unsupported \
                 ARCH=$(ARCH) TCVERSION=$(TCVERSION) 2>/dev/null \
                 | grep -E '^(cross|driver|spk|diyspk|native|python|kernel)/'

# Required is the walk an arch context already defines; optional is what a second walk adds
# when OPTIONAL_DEPENDS are followed too. A set difference, not a label carried down the
# walk: a package under both a required and an optional parent is required.
_gate_walks = req=$$($(_gate_walk)) ; \
	all=$$(WALK_OPTIONAL_DEPENDS=1 $(_gate_walk)) ; \
	opt=$$(comm -13 <(echo "$$req") <(echo "$$all")) ; \
	nreq=$$(echo "$$req" | grep -c .) ; nopt=$$(echo "$$opt" | grep -c .)

# Package in a column of its own, reason after it, the runtime-floor remark shortened and dimmed.
# $(1) the mark before each package; the shell's lbl names the first row.
_gate_fmt = awk -v mark='$(1)' -v lbl="$$lbl" -v dim='$(C_DIM)' -v rst='$(C_RESET)' \
	'{ p = $$1 ; $$1 = "" ; r = substr($$0, 2) ; \
	   gsub(/ \(a runtime floor: no toolchain can lift it\)/, " " dim "(runtime floor)" rst, r) ; \
	   printf "      %-11s %s%-26s %s\n", (NR == 1 ? lbl : ""), mark, p, r }'

# The toolchain the floors were compared against.
_gate_toolchain = gcc $(TC_GCC)$(if $(_OVERLAY_GCC_ON),$(if $(TC_GCC_VENDOR), (overlay; vendor $(TC_GCC_VENDOR)), (overlay))) · glibc $(TC_GLIBC) · kernel $(TC_KERNEL)$(if $(TC_BINUTILS), · binutils $(TC_BINUTILS))$(if $(filter-out stable,$(TC_RUSTC)), · rustc $(TC_RUSTC))

# This package's own OPTIONAL_DEPENDS, as the arch resolved them: those that reached
# DEPENDS are in use, the rest are left out. Read from the two variables, no third walk.
_gate_opt_used = $(patsubst cross/%,%,$(sort $(filter $(OPTIONAL_DEPENDS),$(DEPENDS))))
_gate_opt_left = $(patsubst cross/%,%,$(sort $(filter-out $(DEPENDS),$(OPTIONAL_DEPENDS))))

# Every capability gate in the dependency tree that this arch fails, or nothing when it
# builds. Pure diagnostic: reads the declared floors across the tree, extracts no toolchain.
.PHONY: check
check: SHELL:=/bin/bash
check:  ## Report the capability gates ARCH/TCVERSION fails (see also check-<arch>-<vers>)
	@$(_gate_walks) ; \
	if [ $$nreq -gt 0 ] ; then \
	   v="$(C_RED)REFUSED$(C_RESET) ($$nreq required gate$$([ $$nreq -gt 1 ] && echo s))" ; \
	else \
	   v="$(C_GREEN)OK$(C_RESET)" ; \
	fi ; \
	printf "===>  %s%s%s · %s · check: %s\n" "$(C_BOLD)" "$(NAME)" "$(C_RESET)" "$(ARCH)-$(TCVERSION)" "$$v" ; \
	printf "      %-11s %s\n" "toolchain" "$(_gate_toolchain)" ; \
	if [ $$nreq -gt 0 ] ; then \
	   echo "$$req" | { lbl=required ; $(call _gate_fmt,$(C_RED)✗$(C_RESET) ) ; } ; \
	else \
	   printf "      %-11s %s\n" "required" "all met" ; \
	fi ; \
	$(if $(strip $(OPTIONAL_DEPENDS)),\
	   printf "      %-11s %-10s %s\n" "optional" "in use" "$(or $(_gate_opt_used),-)" ; \
	   printf "      %-11s %-10s %s%s%s\n" "" "left out" "$(if $(_gate_opt_left),$(C_YELLOW))" "$(or $(_gate_opt_left),-)" "$(C_RESET)" ;) \
	if [ $$nopt -gt 0 ] ; then \
	   printf "      %-11s %s%s%s\n" "$(if $(strip $(OPTIONAL_DEPENDS)),,optional)" "$(C_DIM)" "gates below the optional dependencies:" "$(C_RESET)" ; \
	   echo "$$opt" | { lbl= ; $(call _gate_fmt,) ; } ; \
	fi

# The goal-shaped form, for symmetry with arch-<arch>-<vers>. Carries the pair in the goal
# rather than in variables, so the parse it runs under has no ARCH to be refused for.
check-%:
	@$(MAKE) --no-print-directory check \
	    ARCH=$(firstword $(subst -, ,$*)) TCVERSION=$(lastword $(subst -, ,$*))

# The verdict line an arch build starts with: OK and what was left out, or the gates that
# refuse it, which the build is about to stop on. Only the required walk: one tree, not two.
.PHONY: check-brief
check-brief: SHELL:=/bin/bash
check-brief:
	@req=$$($(_gate_walk)) ; nreq=$$(echo "$$req" | grep -c .) ; \
	left="$(_gate_opt_left)" ; \
	if [ $$nreq -gt 0 ] ; then \
	   printf "===>  %-10s %sREFUSED%s · %s required gate%s   %sdetails: make check-%s%s\n" "check" "$(C_RED)" "$(C_RESET)" "$$nreq" "$$([ $$nreq -gt 1 ] && echo s)" "$(C_DIM)" "$(ARCH)-$(TCVERSION)" "$(C_RESET)" ; \
	   echo "$$req" | { lbl= ; $(call _gate_fmt,$(C_RED)✗$(C_RESET) ) ; } ; \
	else \
	   printf "===>  %-10s %sOK%s%s   %sdetails: make check-%s%s\n" "check" "$(C_GREEN)" "$(C_RESET)" \
	      "$${left:+ · $(C_YELLOW)$$(echo $$left | wc -w) optional left out ($$(echo $$left | sed 's/ /, /g'))$(C_RESET)}" \
	      "$(C_DIM)" "$(ARCH)-$(TCVERSION)" "$(C_RESET)" ; \
	fi
