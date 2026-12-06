###############################################################################
# spksrc.common/macros/tools.mk
#
# Locating tools, reading what a Makefile declares, and naming a package's tree.
###############################################################################

# Macro: the top-level directory a build lives in
#
#   $(call tree)                cross, spk, native, python, diyspk, toolchain, toolkit,
#                               overlay, kernel, ...
#   $(call tree,native/cmake)   native
#
# The directory that contains it -- a package, a toolchain, a toolkit, an overlay, a kernel:
# this one (CURDIR) by default, or the one named, as a dependency names it (<tree>/<name>)
# or as a path.
tree = $(notdir $(patsubst %/,%,$(dir $(patsubst %/,%,$(or $(1),$(CURDIR))))))

# Macro: read a variable a Makefile declares
#
#   $(call read_makefile_var,$(TC_DIR)/Makefile,TC_TARGET)
#
# The value of VAR as the file assigns it (VAR = value, VAR := value, VAR ?= value), as
# raw text: a reference inside it is not expanded. Empty when the file or the line is absent.
# A comment after the value is left out, and so are the blanks before it, as make itself
# leaves the comment out of the value: SPK_REV = 9 # unreleased reads 9.
# Remembered per make process, as version_* are: common.mk is read several times per parse.
read_makefile_var = $(if $(filter undefined,$(origin $(call _rmv_key,$(1),$(2)))),$(eval $(call _rmv_key,$(1),$(2)) := $$(call _rmv_read,$(1),$(2))))$($(call _rmv_key,$(1),$(2)))
_rmv_key  = _RMV_$(subst /,_,$(strip $(1)))_$(strip $(2))
_rmv_read = $(shell sed -n '/^$(2)[[:space:]]*[:?]*=/{s/^[^=]*=[[:space:]]*//;s/#.*//;s/[[:space:]]*$$//;p;}' $(1) 2>/dev/null)

# Macro: locate a toolchain tool
#
#   $(call tc,gcc)   $(call tc,ar)   $(call tc,g++)
#
# Absolute path of a cross tool, honouring whichever overlay provides it. A package must
# not build that path itself: an overlay lives somewhere else entirely
# (<consumer>/work/install/usr/local/bin against the toolchain's <work>/<target>/bin) and
# the gcc family carries a version suffix there, so $(TC_PATH)$(TC_PREFIX)gcc silently
# resolves to the vendor compiler whenever an overlay is active.
#
# Falls back to TC_PATH, so the call is correct with no overlay and stays correct when one
# is grafted on -- nothing to revisit in the packages. TC_OVERLAY_<c>_PATH is set wherever the
# arch ships that overlay (spksrc.toolchain/tc_vars.mk), and taken only when it is ON.
#
# Needed by any build system that ignores CC/AR from the environment: ffmpeg takes its
# compilers from --cross-prefix, and a handful of packages pass CC=/AR= on a make line.
_tc_gcc_tools      = gcc g++ c++ cpp gfortran
_tc_binutils_tools = ld as ar nm ranlib strip objdump objcopy readelf

define tc
$(strip \
  $(if $(filter $(1),$(_tc_gcc_tools)),\
    $(or $(if $(_OVERLAY_GCC_ON),$(TC_OVERLAY_GCC_PATH)),$(if $(_OVERLAY_BINUTILS_ON),$(TC_OVERLAY_BINUTILS_GCC_VENDOR_PATH)),$(TC_PATH))$(TC_PREFIX)$(1)$(TC_GCC_SUFFIX),\
  $(if $(filter $(1),$(_tc_binutils_tools)),\
    $(or $(if $(_OVERLAY_BINUTILS_ON),$(TC_OVERLAY_BINUTILS_PATH)),$(TC_PATH))$(TC_PREFIX)$(1),\
    $(TC_PATH)$(TC_PREFIX)$(1))))
endef

# Macro: locate a host tool -- the native counterpart of tc above
#
#   $(call native,gcc)   $(call native,ar)
#
# Absolute path of a tool on the BUILD host, or the bare name when it is absent, so a
# missing tool fails by its own name instead of as an empty command. command -v, not
# which: the former is a POSIX shell builtin, the latter an external binary.
native = $(or $(shell command -v $(1) 2>/dev/null),$(1))
