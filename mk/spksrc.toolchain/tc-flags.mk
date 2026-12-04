###############################################################################
# spksrc.toolchain/tc-flags.mk
#
# Defines compiler, linker, and language tool defaults for the toolchain.
#
# This file:
#  - derives missing toolchain paths (prefix, include, library)
#  - detects optional language support (Fortran)
#  - declares tool mappings (gcc, g++, ld, ar, gfortran, etc.)
#  - assembles default build flags for C, C++, Fortran, and Rust
#
# Variables:
#  TC_PREFIX       : Toolchain binary prefix (<target>-)
#  TC_INCLUDE      : Toolchain include directory (sysroot)
#  TC_LIBRARY      : Toolchain library directory (sysroot)
#  TC_HAS_FORTRAN  : Indicates availability of gfortran
#  TOOLS           : Logical-to-compiler tool mapping
#
# Flags defined:
#  CFLAGS / CPPFLAGS / CXXFLAGS / FFLAGS
#  LDFLAGS
#  RUSTFLAGS
#
# Notes:
#  - Fortran support is inferred from TC_VERS and ARCH, not from filesystem.
#  - Flags include both toolchain sysroot and package install paths.
#
###############################################################################

ifeq ($(strip $(TC_PREFIX)),)
TC_PREFIX = $(TC_TARGET)-
endif

ifeq ($(strip $(TC_INCLUDE)),)
TC_INCLUDE = $(TC_SYSROOT)/usr/include
endif

ifeq ($(strip $(TC_LIBRARY)),)
TC_LIBRARY = $(TC_SYSROOT)/lib
endif

####
# Define capabilities

# Does this toolchain ship a Fortran compiler? Ask it, rather than tabulate per
# DSM/arch. A hardcoded "7.x, SRM 1.3 and 6.2.4-x64 have Fortran" list is a proxy
# that only holds for the stock toolchains: it cannot see a compiler swapped in
# underneath -- a gcc8 overlay, say, adds gfortran to a 6.2.4 arch the list calls
# Fortran-less. Probing the actual binary stays correct whatever provides it.
#
# Lazy on purpose, like TC_HAS_LIBATOMIC: the ifneq's that read it
# force the wildcard, and it only needs to be right where it is consumed -- the
# tc_vars sub-make, which re-parses this file after the toolchain is extracted, so
# the binary is there to find. Cross packages read the baked tc_vars result and
# never re-probe. (At the first, pre-extract parse it is empty; that value is not
# consumed -- the sub-make's is.)
# Through tc, so the gcc overlay's gfortran counts: tc's paths are only set later, by
# overlay-gcc.mk and tc_vars.mk, so nothing below may test this at parse time.
TC_HAS_FORTRAN = $(if $(wildcard $(call tc,gfortran)),1)

# "<meson name>:<autotools and cmake name>:<binary>", no whitespace inside an entry so
# a $(foreach) walks it. ldshared is a driver, not a tool: gcc plus TC_LDSHARED_ARGS.
TOOLS = ld:LD:ld ldshared:LDSHARED:gcc cpp:CPP:cpp nm:NM:nm cc:CC:gcc as:AS:as \
        ranlib:RANLIB:ranlib cxx:CXX:g++ ar:AR:ar strip:STRIP:strip \
        objdump:OBJDUMP:objdump objcopy:OBJCOPY:objcopy readelf:READELF:readelf
TOOLS += $(if $(strip $(TC_HAS_FORTRAN)),fc:FC:gfortran)

# Fields of a TOOLS entry.
tool_role = $(word 1,$(subst :, ,$(1)))
tool_var  = $(word 2,$(subst :, ,$(1)))
tool_bin  = $(word 3,$(subst :, ,$(1)))

# What turns the ldshared gcc into a shared link, on the target side. Stripped, so
# the flags read the same whether or not a binutils overlay contributes one.
TC_LDSHARED_ARGS = $(strip -shared $(OVERLAY_BINUTILS_FLAG))

# TC_EXTRA_LDFLAGS carries the ABI to the link and adds what a toolchain declares
# for the linker. The ABI (TC_EXTRA_BUILD_FLAGS -- the -march/-mcpu/... flags folded
# into every language just below) must reach the gcc link driver too, so it picks the
# right multilib and startfiles. On top of that: -lrt for glibc<2.17 (clock_gettime)
# and -latomic for targets without native 64-bit atomics (ARMv5, PowerPC e500v2),
# both previously carried as per-package arch lists (cups/flac). -latomic is dropped
# where the gcc does not ship it -- a gcc that old predates the __atomic_* builtins
# and emits __sync_* instead, so it never needs the library. Kept lazy via a captured
# copy: TC_HAS_LIBATOMIC runs the compiler, not extracted yet while the
# toolchain is being parsed.
#
# These libs are declared toolchain-wide, not per package, so they land on every link --
# yet most binaries call neither clock_gettime nor an atomic builtin. They used to be
# wrapped in -Wl,--as-needed ... -Wl,--no-as-needed to record a librt/libatomic
# dependency only where the objects reference one.
#
# That cannot work from here. LDFLAGS precedes the objects on every link line, and
# --as-needed keeps a library only if it resolves a symbol that is ALREADY undefined
# where the linker sees it. At the front of the line no object has been read yet, so
# nothing is undefined and the libraries are always discarded -- measured identical to
# passing nothing at all:
#
#   -Wl,--as-needed -lrt -Wl,--no-as-needed  ... -lsrt   undefined reference to clock_gettime
#   (nothing)                                ... -lsrt   undefined reference to clock_gettime
#   -lrt                                     ... -lsrt   links, DT_NEEDED librt
#
# So the bracket is dropped and the libraries are linked outright. The cost is a
# DT_NEEDED that may go unused on the archs whose toolchain declares one; both librt and
# libatomic ship with the glibc already on the device, so an unused entry costs a mapping
# and nothing else -- against a link that fails outright, or a package carrying its own
# workaround to put the library back.
_TC_EXTRA_LDFLAGS := $(TC_EXTRA_LDFLAGS)
_tc_ld_syslibs = $(if $(TC_HAS_LIBATOMIC),$(_TC_EXTRA_LDFLAGS),$(filter-out -latomic,$(_TC_EXTRA_LDFLAGS)))
TC_EXTRA_LDFLAGS = $(TC_EXTRA_BUILD_FLAGS) $(_tc_ld_syslibs)

# The same libraries for after the objects, where --as-needed keeps only what is called
# (autotools LIBS, CMake STANDARD_LIBRARIES). push-state needs ld >= 2.26: the binutils
# overlay; the vendor ld resets to --no-as-needed instead.
_tc_libs_push = -Wl,--push-state,--as-needed $(strip $(_tc_ld_syslibs)) -Wl,--pop-state
_tc_libs_plain = -Wl,--as-needed $(strip $(_tc_ld_syslibs)) -Wl,--no-as-needed
TC_EXTRA_LIBS = $(if $(strip $(_tc_ld_syslibs)),$(if $(_OVERLAY_BINUTILS_ON),$(_tc_libs_push),$(_tc_libs_plain)))

# TC_EXTRA_BUILD_FLAGS holds the target's ABI/arch flags (-march, -mcpu, -mfpu,
# -mfloat-abi, -mthumb, ...). They select the ABI, so they must reach every language
# (and the link, above) -- passing them only to CFLAGS would silently build C++ or
# Fortran objects with a different ABI. Fold them once into each per-language
# TC_EXTRA_<LANG>FLAGS, which then becomes the single residual list that language
# reads: the ABI first, then whatever a toolchain adds for that language -- always
# last in the chain, and a clean place to extend.
#
# TC_EXTRA_RUSTFLAGS is left out on purpose: rustc takes its ABI another way
# (-Ctarget-cpu, in TC_EXTRA_RUSTFLAGS already), and rust's C dependencies get the
# build flags through CFLAGS_<target> = TC_EXTRA_CFLAGS in tc-rust.mk.
TC_EXTRA_CFLAGS   := $(TC_EXTRA_BUILD_FLAGS) $(TC_EXTRA_CFLAGS)
TC_EXTRA_CPPFLAGS := $(TC_EXTRA_BUILD_FLAGS) $(TC_EXTRA_CPPFLAGS)
TC_EXTRA_CXXFLAGS := $(TC_EXTRA_BUILD_FLAGS) $(TC_EXTRA_CXXFLAGS)
TC_EXTRA_FFLAGS   := $(TC_EXTRA_BUILD_FLAGS) $(TC_EXTRA_FFLAGS)

####
# Define regular build flags -- each language reads its own residual list, ABI
# already folded in, kept last so a package/toolchain addition stays at the end.

CFLAGS += -I$(abspath $(TC_WORK_DIR)/$(TC_TARGET)/$(TC_INCLUDE))
CFLAGS += -I$(abspath $(INSTALL_DIR)/$(INSTALL_PREFIX)/include)
CFLAGS += $(TC_EXTRA_CFLAGS)

CPPFLAGS += -I$(abspath $(TC_WORK_DIR)/$(TC_TARGET)/$(TC_INCLUDE))
CPPFLAGS += -I$(abspath $(INSTALL_DIR)/$(INSTALL_PREFIX)/include)
CPPFLAGS += $(TC_EXTRA_CPPFLAGS)

CXXFLAGS += -I$(abspath $(TC_WORK_DIR)/$(TC_TARGET)/$(TC_INCLUDE))
CXXFLAGS += -I$(abspath $(INSTALL_DIR)/$(INSTALL_PREFIX)/include)
CXXFLAGS += $(TC_EXTRA_CXXFLAGS)

FFLAGS += -I$(abspath $(TC_WORK_DIR)/$(TC_TARGET)/$(TC_INCLUDE))
FFLAGS += -I$(abspath $(INSTALL_DIR)/$(INSTALL_PREFIX)/include)
FFLAGS += $(TC_EXTRA_FFLAGS)

LDFLAGS += -L$(abspath $(TC_WORK_DIR)/$(TC_TARGET)/$(TC_LIBRARY))
LDFLAGS += -L$(abspath $(INSTALL_DIR)/$(INSTALL_PREFIX)/lib)
LDFLAGS += -Wl,--rpath-link,$(abspath $(INSTALL_DIR)/$(INSTALL_PREFIX)/lib)
LDFLAGS += -Wl,--rpath,$(abspath $(INSTALL_PREFIX)/lib)
LDFLAGS += $(TC_EXTRA_LDFLAGS)

RUSTFLAGS += -Clink-arg=-L$(abspath $(TC_WORK_DIR)/$(TC_TARGET)/$(TC_LIBRARY))
RUSTFLAGS += -Clink-arg=-L$(abspath $(INSTALL_DIR)/$(INSTALL_PREFIX)/lib)
RUSTFLAGS += -Clink-arg=-Wl,--rpath-link,$(abspath $(INSTALL_DIR)/$(INSTALL_PREFIX)/lib)
RUSTFLAGS += -Clink-arg=-Wl,--rpath,$(abspath $(INSTALL_PREFIX)/lib)
