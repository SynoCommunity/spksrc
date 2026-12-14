###############################################################################
# spksrc.toolchain/overlay/binutils.mk
#
# OVERLAY_BINUTILS, consumer side: a modern GNU binutils for this (arch, DSM). Member of the
# OVERLAY_<component> family; the switches and their defaults are in spksrc.common/overlay.mk,
# this file applies them.
#
# Two scopes draw on the same download:
#   OVERLAY_BINUTILS        GLOBAL -- as/ld (and ar, nm, strip, ...) for every compilation,
#                           baked into tc_vars. On by default; beside the vendor gcc, through
#                           the drivers below (marvell-f rewritten to armv5te).
#   RUSTC_LINK_VIA_BINUTILS_OVERLAY
#                           NARROW -- only the Rust link, C keeps the vendor as/ld. On by
#                           default where this overlay is newer; a link takes no -mcpu.
#                           ppc853x REQUIRES it: its 2008 ld 2.18 mishandles Rust's TLS/PIE.
#
# PRODUCED by native/binutils-<ver>, CONSUMED here by downloading the published .txz through
# overlay/syno-<arch>-<dsm>_binutils-<ver> -- no per-build recompile in CI.
###############################################################################

# The extracted cross tools (<target>-ld, <target>-as, ...), inside the CONSUMER's own work
# dir -- _OVERLAY_BINUTILS_DIR is that directory. Keeping each overlay self-contained is what
# lets two versions of one component coexist; only these pointers then decide which is used.
OVERLAY_BINUTILS_BIN  = $(_OVERLAY_BINUTILS_DIR)/work/install/usr/local/bin
# gcc invokes 'as'/'ld' UNPREFIXED via -B, but the tools are <target>-prefixed, so a shim dir
# carries unprefixed symlinks (built by the consumer's POST_INSTALL at $(WORK_DIR)/shim).
# Absolute, so the -B path baked into tc_vars is stable across checkouts.
OVERLAY_BINUTILS_SHIM = $(_OVERLAY_BINUTILS_DIR)/work/shim
# Beside the vendor gcc, -B in the flags is not enough: a link that drops LDFLAGS lets gcc
# fall back to the vendor ld, which cannot read what the overlay as emitted (x86_64
# R_X86_64_REX_GOTPCRELX). These drivers carry -B themselves, as the gcc overlay's
# libexec as/ld links do; the tc macro returns them while binutils is ON and gcc OFF.
# An overlay's Makefile may name, in OVERLAY_BINUTILS_GCC_VENDOR_CPU, the cpu options its
# drivers pass when the caller picks no cpu or arch itself (88f6281: marvell-f).
# A 32-bit vendor gcc (88f6281, hi3535) ships a 32-bit LTO plugin, which the 64-bit ld 2.30
# cannot load: its drivers end with -fno-use-linker-plugin, and LTO links through collect2.
OVERLAY_BINUTILS_GCC_VENDOR_DIR = $(_OVERLAY_BINUTILS_DIR)/work/vendor-gcc
_OVERLAY_BINUTILS_GCC_VENDOR_CPU = $(call read_makefile_var,$(firstword $(_OVERLAY_BINUTILS_DIR))/Makefile,OVERLAY_BINUTILS_GCC_VENDOR_CPU)
# GLOBAL redirect, folded into CFLAGS/CXXFLAGS/LDFLAGS/FFLAGS by tc_vars. Empty unless the
# global overlay is active -- a -B into a shim that never gets built would silently leave
# every compile on the vendor as/ld.
OVERLAY_BINUTILS_FLAG = $(if $(_OVERLAY_BINUTILS_ON),-B$(OVERLAY_BINUTILS_SHIM))

# `make clean` on the base toolchain also cleans whichever overlay consumers it has, so a
# rebuild re-extracts them instead of reusing a stale install. Only ADDS a prerequisite to the
# generic clean; the consumers go through native-install.mk, so this never recurses. The last
# message labels the base's own rm, which the generic recipe prints unlabelled right after --
# otherwise it reads as a second pass over the last consumer.
ifneq ($(strip $(TC_OVERLAY_ALL)),)
clean: clean-overlay-consumers
.PHONY: clean-overlay-consumers
clean-overlay-consumers:
	@for d in $(TC_OVERLAY_ALL) ; do \
	  if [ -d "$$d" ] ; then $(MSG) "clean consumer $$(basename $$d)" ; $(MAKE) --no-print-directory -C "$$d" clean ; fi ; \
	done
	@$(MSG) "clean toolchain $(TC)"
endif

# Run by every build at tcvars time: extracts the overlay if missing (the toolchain's _all is
# skipped once its cookie exists; MAKEFLAGS cleared), then writes the vendor gcc drivers:
#  x  the cpu options the overlay's Makefile names (OVERLAY_BINUTILS_GCC_VENDOR_CPU)
#  l  -fno-use-linker-plugin where the LTO plugin is 32-bit: od reads byte 4 of its ELF
#     header, EI_CLASS (1 = 32-bit, 2 = 64-bit)
# Beside them, links to the vendor gcc-ar, gcc-nm and gcc-ranlib under the same prefixed
# names: CMake looks for them next to the compiler to archive LTO objects. Links, as -B
# means nothing to them; a toolchain older than gcc 4.7 has none.
.PHONY: overlay-binutils-install
overlay-binutils-install:
	@$(if $(_OVERLAY_BINUTILS_ON),MAKEFLAGS= $(MAKE) --no-print-directory -C $(firstword $(_OVERLAY_BINUTILS_DIR)),:)
ifneq ($(strip $(_OVERLAY_BINUTILS_DIR)),)
	@mkdir -p $(OVERLAY_BINUTILS_GCC_VENDOR_DIR) ; \
	x='$(_OVERLAY_BINUTILS_GCC_VENDOR_CPU)' ; \
	l= ; p=$$($(TC_PATH)$(TC_PREFIX)gcc -print-prog-name=liblto_plugin.so 2>/dev/null) ; \
	[ -f "$$p" ] && [ "$$(od -An -t u1 -j4 -N1 "$$p" | tr -d ' ')" = 1 ] && l=' -fno-use-linker-plugin' ; \
	for t in $(_tc_gcc_tools) ; do \
	  v=$(TC_PATH)$(TC_PREFIX)$$t ; w=$(OVERLAY_BINUTILS_GCC_VENDOR_DIR)/$(TC_PREFIX)$$t ; \
	  [ -x "$$v" ] || continue ; \
	  { printf '#!/bin/sh\n' ; \
	    [ -n "$$x" ] && printf 'case " $$* " in *" -mcpu="*|*" -march="*) x= ;; *) x="%s" ;; esac\n' "$$x" ; \
	    printf 'exec "%s" -B"%s" $${x} "$$@"%s\n' "$$v" "$(OVERLAY_BINUTILS_SHIM)" "$$l" ; } > $$w.tmp && chmod 755 $$w.tmp && mv -f $$w.tmp $$w ; \
	done ; \
	for t in gcc-ar gcc-nm gcc-ranlib ; do \
	  v=$(TC_PATH)$(TC_PREFIX)$$t ; \
	  [ -x "$$v" ] && ln -sfn "$$v" $(OVERLAY_BINUTILS_GCC_VENDOR_DIR)/$(TC_PREFIX)$$t ; \
	done ; true
endif
# The tc_vars files wait for it: tcvars runs under the caller's jobserver.
generate_tc_vars_mk generate_tc_vars_other: overlay-binutils-install

# Report a degraded or risky state. Conditions AND wording both come from
# spksrc.common/overlay.mk; this only picks which one to print. Hung off tcvars (not _all):
# the switches are a PER-PACKAGE choice, and _all is skipped once the toolchain cookie exists.
.PHONY: overlay-binutils-warn
overlay-binutils-warn:
	@$(call overlay_warn,BINUTILS,VERSION_MISSING MISSING)
