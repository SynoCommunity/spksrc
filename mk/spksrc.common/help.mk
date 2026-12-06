###############################################################################
# spksrc.common/help.mk
#
# Package-level, context-aware `make help`. Included via spksrc.common.mk (after
# 'default: all' so it never becomes the default goal), it only defines the
# target inside a package directory (cross/, spk/, native/, toolchain/,
# toolkit/, kernel/, diyspk/, python/) - detected from the parent directory
# name - so it never collides with the orchestration help in the root Makefile.
###############################################################################

# spksrc.common.mk may be included more than once by a package; guard so the
# help recipe is defined only once (avoids "overriding recipe" warnings).
ifndef SPKSRC_HELP_MK
SPKSRC_HELP_MK := 1

# Never activate at the repo root (the root Makefile has its own help), even if
# the spksrc checkout happens to live under a parent directory named like a
# package tree (e.g. /home/user/spk/spksrc).
ifneq ($(CURDIR),$(BASEDIR))
ifneq ($(filter $(_SPKSRC_TREE),cross spk native toolchain toolkit kernel diyspk python),)

# Build lifecycle steps; spk/cross/diyspk additionally generate a PLIST.
HELP_STEPS := download checksum extract patch configure compile install
ifneq ($(filter $(_SPKSRC_TREE),cross spk diyspk),)
HELP_STEPS += plist
endif

# Python wheel targets apply to spk/diyspk packages that set PYTHON_PACKAGE or
# are themselves a python3* package. Deferred (=) so it is evaluated when the
# recipe runs: PYTHON_PACKAGE is often set *after* spksrc.common.mk is included.
HELP_PYTHON = $(strip $(PYTHON_PACKAGE))$(filter python3%,$(SPK_NAME) $(PKG_NAME))

.PHONY: help
help:
	@printf "\n$(C_BOLD)%s$(C_RESET)  (%s package)\n" "$(or $(SPK_NAME),$(PKG_NAME),$(notdir $(CURDIR)))" "$(_SPKSRC_TREE)"
ifeq ($(_SPKSRC_TREE),python)
	@printf "\n  $(C_YELLOW)%s$(C_RESET)\n" "built only as an spk dependency - it has no direct build here"
else
	@printf "\n$(C_BOLD)Build$(C_RESET)\n"
ifneq ($(filter $(_SPKSRC_TREE),cross spk kernel diyspk),)
	@printf "  $(C_CYAN)%-24s$(C_RESET) %s\n" "arch-<arch>-<tcvers>" "build for one arch/version (e.g. arch-x64-7.1)"
endif
ifneq ($(filter $(_SPKSRC_TREE),cross spk native diyspk),)
	@printf "  $(C_CYAN)%-24s$(C_RESET) %s\n" "<step>" "run one build step, in order:"
	@printf "  %-24s   %s\n" "" "$(HELP_STEPS)"
endif
ifneq ($(filter $(_SPKSRC_TREE),cross spk kernel diyspk),)
	@printf "  $(C_YELLOW)%s$(C_RESET)\n" "  every <step> except download needs ARCH=<arch> TCVERSION=<tcvers>"
endif
ifeq ($(_SPKSRC_TREE),toolchain)
	@printf "  $(C_CYAN)%-24s$(C_RESET) %s\n" "tc_vars" "show the toolchain variables (TC_GCC, ...)"
endif
ifeq ($(_SPKSRC_TREE),toolkit)
	@printf "  $(C_CYAN)%-24s$(C_RESET) %s\n" "tk_vars" "show the toolkit variables"
endif
	@printf "  $(C_CYAN)%-24s$(C_RESET) %s\n" "rustup <args>" "run rustup for the rust toolchain (e.g. make rustup show)"
ifneq ($(filter $(_SPKSRC_TREE),cross spk diyspk),)
	@printf "  $(C_CYAN)%-24s$(C_RESET) %s\n" "check-<arch>-<tcvers>" "list the capability gates an arch fails (also: ARCH=.. TCVERSION=.. check)"
	@printf "  $(C_CYAN)%-24s$(C_RESET) %s\n" "overlay-<arch>-<tcvers>" "what each overlay resolves to for an arch, and its work dir (also: ARCH=.. TCVERSION=.. overlay)"
	@printf "  $(C_CYAN)%-24s$(C_RESET) %s\n" "help-<arch>-<tcvers>" "this help, then that arch's overlays and check (also: ARCH=.. TCVERSION=.. help)"
endif
ifneq ($(filter $(_SPKSRC_TREE),cross spk diyspk),)
	@printf "\n$(C_BOLD)Multi-arch$(C_RESET)  (needs 'make setup' once at the spksrc root first)\n"
	@printf "  $(C_CYAN)%-24s$(C_RESET) %s\n" "all-supported" "build for every supported arch"
	@printf "  $(C_CYAN)%-24s$(C_RESET) %s\n" "all-latest" "build for the latest toolchains only"
ifneq ($(filter $(_SPKSRC_TREE),spk diyspk),)
	@printf "  $(C_CYAN)%-24s$(C_RESET) %s\n" "publish-all-supported" "build and publish every supported arch (after 'make setup-synocommunity' + PUBLISH_API_KEY)"
	@printf "  $(C_CYAN)%-24s$(C_RESET) %s\n" "publish-all-latest" "build and publish the latest toolchains only"
endif
endif
ifneq ($(filter $(_SPKSRC_TREE),spk diyspk),)
	@if [ -n "$(HELP_PYTHON)" ]; then \
	  printf "\n$(C_BOLD)Python wheels$(C_RESET)  (WHEELS=\"pkg1==ver pkg2==ver ...\" restricts the (re)build to those wheels; unset rebuilds all of the package's wheels, or its default crossenv)\n" ; \
	  printf "  $(C_CYAN)%-24s$(C_RESET) %s\n" "wheel-<arch>-<tcvers>" "build the package's wheels for one arch" ; \
	  printf "  $(C_CYAN)%-24s$(C_RESET) %s\n" "crossenv-<arch>-<tcvers>" "build the cross-compilation Python venv" ; \
	  printf "  $(C_CYAN)%-24s$(C_RESET) %s\n" "download-wheels" "download the wheel sources only" ; \
	  printf "  $(C_CYAN)%-24s$(C_RESET) %s\n" "wheelclean" "remove wheel build state (run before rebuilding)" ; \
	  printf "  $(C_CYAN)%-24s$(C_RESET) %s\n" "wheelcleancache" "remove the local pip cache only (work-*/pip)" ; \
	  printf "  $(C_CYAN)%-24s$(C_RESET) %s\n" "wheelcleanall" "wheelclean + caches, incl. the shared distrib/pip" ; \
	  printf "  $(C_CYAN)%-24s$(C_RESET) %s\n" "crossenvclean" "remove the crossenv and wheel state" ; \
	  printf "  $(C_CYAN)%-24s$(C_RESET) %s\n" "crossenvcleanall" "remove the crossenv, wheels and all caches" ; \
	fi
endif
endif
ifneq ($(filter $(_SPKSRC_TREE),cross spk diyspk),)
	@printf "\n$(C_BOLD)Overlays$(C_RESET)  (legacy archs only: a custom rustc / a modern binutils shipped beside the toolchain)\n"
	@printf "  $(C_CYAN)%-24s$(C_RESET) %-62s $(C_GREEN)%s$(C_RESET)\n" "OVERLAY_RUSTC=0|1" "custom from-source rustc + synology triple" "current: $(strip $(OVERLAY_RUSTC))"
	@printf "  $(C_CYAN)%-24s$(C_RESET) %-62s $(C_GREEN)%s$(C_RESET)\n" "OVERLAY_BINUTILS=0|1" "overlay as/ld for every compile, not just the rust link" "current: $(strip $(OVERLAY_BINUTILS))"
	@printf "  $(C_YELLOW)%s$(C_RESET)\n" "  command line > environment > local.mk > built-in defaults -- so 'make setup' puts"
	@printf "  $(C_YELLOW)%s$(C_RESET)\n" "  them in local.mk with ?=, and OVERLAY_BINUTILS=1 make ... still overrides for one build"
	@if [ -n "$(strip $(ARCH))" ]; then \
	  printf "  $(C_YELLOW)%s$(C_RESET)\n" "  what they resolve to for $(ARCH)-$(TCVERSION): below (also: make overlay-$(ARCH)-$(TCVERSION))" ; \
	else \
	  printf "  $(C_YELLOW)%s$(C_RESET)\n" "  help-<arch>-<tcvers> (or ARCH=... TCVERSION=...) adds that arch's overlays and check" ; \
	fi
	@printf "  $(C_YELLOW)%s$(C_RESET)\n" "  details: docs/framework/toolchain.md (Overlay switches)"
endif
	@printf "\n$(C_BOLD)Inspect$(C_RESET)\n"
	@printf "  $(C_CYAN)%-24s$(C_RESET) %s\n" "dependency-tree" "print the resolved dependency graph"
	@printf "  $(C_CYAN)%-24s$(C_RESET) %s\n" "dependency-flat" "flat, de-duplicated dependency list"
	@printf "  $(C_CYAN)%-24s$(C_RESET) %s\n" "dependency-list" "raw per-package dependency list"
	@printf "  $(C_YELLOW)%s$(C_RESET)\n" "  DEPENDS_TYPE=\"DEPENDS BUILD_DEPENDS OPTIONAL_DEPENDS NATIVE_DEPENDS\" filters flat/list output"
	@printf "  $(C_YELLOW)%s$(C_RESET)\n" "  EXCLUDE_DEPENDS=\"cross/foo ...\" skips those dependencies and their subtrees"
	@printf "  $(C_YELLOW)%s$(C_RESET)\n" "  ARCH=... TCVERSION=... resolves the graph in that toolchain context"
ifneq ($(_SPKSRC_TREE),python)
	@printf "\n$(C_BOLD)Cleanup$(C_RESET)\n"
	@printf "  $(C_CYAN)%-24s$(C_RESET) %s\n" "clean" "remove all work directories"
	@printf "  $(C_CYAN)%-24s$(C_RESET) %s\n" "smart-clean" "remove this package's source and cookies (needs ARCH+TCVERSION)"
	@printf "\n$(C_BOLD)Maintenance$(C_RESET)\n"
	@printf "  $(C_CYAN)%-24s$(C_RESET) %s\n" "download" "fetch the source archive(s)"
	@printf "  $(C_CYAN)%-24s$(C_RESET) %s\n" "digests" "regenerate the digests file (auto-runs download)"
	@printf "  $(C_YELLOW)%s$(C_RESET)\n" "  to refresh digests: make clean, delete the file in distrib/, then make digests"
endif
ifneq ($(filter $(_SPKSRC_TREE),cross spk diyspk),)
	@# With an arch: its overlays and check, the same whether asked as help-<arch>-<tcvers>.
	@# The versions this make defaulted are exported: unset for overlay, which reports them so.
	@if [ -n "$(strip $(ARCH))" ]; then \
	  printf "\n$(C_BOLD)%s$(C_RESET)\n" "$(ARCH)-$(TCVERSION)" ; \
	  env $(foreach c,BINUTILS GCC RUSTC,$(if $(_OVERLAY_$(c)_VERSION_DEFAULTED),-u OVERLAY_$(c)_VERSION)) \
	    $(MAKE) --no-print-directory overlay ; \
	  $(MAKE) --no-print-directory check ; \
	fi
endif
	@printf "\nRun $(C_CYAN)make help$(C_RESET) at the spksrc root for repo-wide targets (setup, ...)\n\n"

# The goal-shaped form of 'make help ARCH=<arch> TCVERSION=<tcvers>', which it runs as is.
help-%:
	@$(MAKE) --no-print-directory help \
	    ARCH=$(firstword $(subst -, ,$*)) TCVERSION=$(lastword $(subst -, ,$*))

endif

endif

endif
