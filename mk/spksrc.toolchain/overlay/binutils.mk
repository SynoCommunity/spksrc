###############################################################################
# spksrc.toolchain/overlay/binutils.mk
#
# The binutils overlay, on the toolchain's side: its paths, and the vendor gcc drivers that go
# through it. spksrc.common/overlay.mk decides whether it is used.
#
# One download, two uses:
#   OVERLAY_BINUTILS                 every compile takes its as/ld, and its ar, nm, strip...
#                                    On by default.
#   RUSTC_LINK_VIA_BINUTILS_OVERLAY  the Rust link alone; C keeps the vendor's. On by default
#                                    with a rust overlay, or where this one is newer. ppc853x
#                                    needs it: its ld 2.18 (2008) mishandles Rust's TLS/PIE.
#
# Built by native/binutils-<ver>, and published: overlay/syno-<arch>-<dsm>_binutils-<ver>
# downloads it, so no build compiles it again.
###############################################################################

# -----------------------------------------------------------------------------
# Where the overlay is
# -----------------------------------------------------------------------------
# In the overlay's own work dir: two versions can stand side by side, and these say which one
# is used. BIN has the tools under their prefixed names, <target>-ld and <target>-as.
OVERLAY_BINUTILS_BIN  = $(_OVERLAY_BINUTILS_DIR)/work/install/usr/local/bin

# gcc looks for plain 'as' and 'ld' in the directory -B gives: links to them, made when the
# overlay installs. An absolute path, as the tc_vars files record it.
OVERLAY_BINUTILS_SHIM = $(_OVERLAY_BINUTILS_DIR)/work/shim

# The vendor gcc drivers that pass -B themselves (written below). -B in the flags is not
# enough: a link that drops LDFLAGS would take the vendor ld, which cannot read what the
# overlay's as emitted. The tc macro gives them while binutils is on and gcc off.
OVERLAY_BINUTILS_GCC_VENDOR_DIR = $(_OVERLAY_BINUTILS_DIR)/work/vendor-gcc
_OVERLAY_BINUTILS_GCC_VENDOR_CPU = $(call read_makefile_var,$(firstword $(_OVERLAY_BINUTILS_DIR))/Makefile,OVERLAY_BINUTILS_GCC_VENDOR_CPU)

# -B for CFLAGS, CXXFLAGS, FFLAGS and LDFLAGS. Empty with the overlay off: gcc says nothing of
# a -B directory that does not exist, and would use the vendor as/ld.
OVERLAY_BINUTILS_FLAG = $(if $(_OVERLAY_BINUTILS_ON),-B$(OVERLAY_BINUTILS_SHIM))

# -----------------------------------------------------------------------------
# Cleaning the toolchain cleans its overlays
# -----------------------------------------------------------------------------
# So that the next build installs them again. Added to the generic clean, whose own rm the
# last message announces.
ifneq ($(strip $(TC_OVERLAY_ALL)),)
clean: clean-overlay-consumers
.PHONY: clean-overlay-consumers
clean-overlay-consumers:
	@for d in $(TC_OVERLAY_ALL) ; do \
	  if [ -d "$$d" ] ; then $(MSG) "clean consumer $$(basename $$d)" ; $(MAKE) --no-print-directory -C "$$d" clean ; fi ; \
	done
	@$(MSG) "clean toolchain $(TC)"
endif

# -----------------------------------------------------------------------------
# Write the vendor gcc drivers
# -----------------------------------------------------------------------------
# Once the overlays are installed, and at each request for the toolchain (spksrc.toolchain.mk).
# Each is a script that runs the vendor's with -B, and:
#  x  the cpu options the overlay's Makefile names (OVERLAY_BINUTILS_GCC_VENDOR_CPU), when the
#     caller gives no -mcpu or -march: 88f6281's gcc defaults to a cpu the as 2.30 does not know
#  l  -fno-use-linker-plugin where the vendor's LTO plugin is 32-bit (88f6281, hi3535): the
#     64-bit ld cannot load it, and LTO then links through collect2. Byte 4 of its ELF
#     header tells (EI_CLASS): 1 is 32-bit, 2 is 64-bit
#
# Beside them, links to the vendor gcc-ar, gcc-nm and gcc-ranlib: CMake looks for them next to
# the compiler to archive LTO objects. gcc has them from 4.7 on.
.PHONY: overlay-binutils-gcc-vendor
overlay-binutils-gcc-vendor: toolchain-overlays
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

# -----------------------------------------------------------------------------
# Say when the overlay asked for is not there
# -----------------------------------------------------------------------------
# What to say and when is in spksrc.common/overlay/warnings.mk. Run by tcvars, not by _all: the
# switches are each package's choice, and _all is skipped once the toolchain is installed.
.PHONY: overlay-binutils-warn
overlay-binutils-warn:
	@$(call overlay_warn,BINUTILS,VERSION_MISSING MISSING)
