###############################################################################
# spksrc.common/help.mk
#
# Package-level, context-aware `make help`. Included via spksrc.common.mk (after
# 'default: all' so it never becomes the default goal), it only defines the
# target inside a package directory (cross/, spk/, native/, toolchain/,
# toolkit/, kernel/, diyspk/, python/) - detected from the parent directory
# name - so it never collides with the orchestration help in the root Makefile.
# help.py prints it.
###############################################################################

# spksrc.common.mk may be included more than once by a package; guard so the
# help recipe is defined only once (avoids "overriding recipe" warnings).
ifndef SPKSRC_HELP_MK
SPKSRC_HELP_MK := 1

# Never activate at the repo root (the root Makefile has its own help), even if
# the spksrc checkout happens to live under a parent directory named like a
# package tree (e.g. /home/user/spk/spksrc).
ifneq ($(CURDIR),$(BASEDIR))
ifneq ($(filter $(call tree),cross spk native toolchain overlay toolkit kernel diyspk python),)

HELP_NAME = $(or $(SPK_NAME),$(PKG_NAME),$(notdir $(CURDIR)))
HELP_TREE = $(call tree)
# Python wheel targets apply to spk/diyspk packages that set PYTHON_PACKAGE or
# are themselves a python3* package. Deferred (=) so it is evaluated when the
# recipe runs: PYTHON_PACKAGE is often set *after* spksrc.common.mk is included.
HELP_PYTHON = $(strip $(PYTHON_PACKAGE))$(filter python3%,$(SPK_NAME) $(PKG_NAME))

$(foreach c,OVERLAY OVERLAY_RUSTC OVERLAY_BINUTILS,$(eval HELP_$(c) = $$(if $$(strip $$($(c))),$$(call on_off,$$($(c))))))

.PHONY: help
help:
	@{ $(call report_vars,HELP_NAME HELP_TREE HELP_PYTHON ARCH TCVERSION HELP_OVERLAY HELP_OVERLAY_RUSTC HELP_OVERLAY_BINUTILS) } | $(call report,help,package)
ifneq ($(filter $(call tree),cross spk diyspk),)
	@# With an arch: its overlays and check, the same whether asked as help-<arch>-<tcvers>.
	@# The versions this make defaulted are exported: unset for overlay, which reports them so.
	@if [ -n "$(strip $(ARCH))" ]; then \
	  env $(foreach c,BINUTILS GCC RUSTC,$(if $(_OVERLAY_$(c)_VERSION_DEFAULTED),-u OVERLAY_$(c)_VERSION)) \
	    $(MAKE) --no-print-directory overlay ; \
	  $(MAKE) --no-print-directory check ; \
	fi
endif

# The goal-shaped form of 'make help ARCH=<arch> TCVERSION=<tcvers>', which it runs as is.
help-%:
	@$(MAKE) --no-print-directory help \
	    ARCH=$(firstword $(subst -, ,$*)) TCVERSION=$(lastword $(subst -, ,$*))

endif

endif

endif
