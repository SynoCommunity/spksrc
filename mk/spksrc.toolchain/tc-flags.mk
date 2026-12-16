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
# TC_EXTRA_LIBS also goes after the objects: autotools LIBS, CMake STANDARD_LIBRARIES; meson's
# c_link_args (TC_EXTRA_LDFLAGS) already follow them. A package's own --as-needed keeps it there.
TC_EXTRA_LIBS = $(strip $(if $(TC_HAS_LIBATOMIC),$(_TC_EXTRA_LDFLAGS),$(filter-out -latomic,$(_TC_EXTRA_LDFLAGS))))
TC_EXTRA_LDFLAGS = $(TC_EXTRA_BUILD_FLAGS) $(TC_EXTRA_LIBS)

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

# The toolchain's include directory. With the gcc overlay it comes last (-idirafter): on
# ppc853x-5.2 it has gcc 4.3.7's own headers, which redeclare what gcc 8.5 provides. Not
# dropped, as it also has some the sysroot lacks (FlexLexer.h, sysfs/).
TC_INCLUDE_FLAG = $(if $(_OVERLAY_GCC_ON),-idirafter ,-I)$(abspath $(TC_WORK_DIR)/$(TC_TARGET)/$(TC_INCLUDE))

CFLAGS += $(TC_INCLUDE_FLAG)
CFLAGS += -I$(abspath $(INSTALL_DIR)/$(INSTALL_PREFIX)/include)
CFLAGS += $(TC_EXTRA_CFLAGS)

CPPFLAGS += $(TC_INCLUDE_FLAG)
CPPFLAGS += -I$(abspath $(INSTALL_DIR)/$(INSTALL_PREFIX)/include)
CPPFLAGS += $(TC_EXTRA_CPPFLAGS)

CXXFLAGS += $(TC_INCLUDE_FLAG)
CXXFLAGS += -I$(abspath $(INSTALL_DIR)/$(INSTALL_PREFIX)/include)
CXXFLAGS += $(TC_EXTRA_CXXFLAGS)

FFLAGS += $(TC_INCLUDE_FLAG)
FFLAGS += -I$(abspath $(INSTALL_DIR)/$(INSTALL_PREFIX)/include)
FFLAGS += $(TC_EXTRA_FFLAGS)

# The gcc overlay's runtimes come first: the sysroot has the vendor's libstdc++, too old for the
# C++11 ABI gcc 8.5 compiles for (std::__cxx11). --rpath-link too, as ld does not use -L for what
# a shared library needs in turn. Lazy: the directory exists once the overlay is installed.
ifeq ($(_OVERLAY_GCC_ON),1)
_TC_GCC_OVERLAY_LIBS = $(wildcard $(firstword $(_OVERLAY_GCC_DIR))/work/install/usr/local/lib/gcc/$(TC_TARGET)/*)
LDFLAGS += $(addprefix -L,$(_TC_GCC_OVERLAY_LIBS))
LDFLAGS += $(addprefix -Wl$(,)--rpath-link$(,),$(_TC_GCC_OVERLAY_LIBS))
# The Rust link too: a library it takes can need them (libcrypto and libatomic.so.1).
RUSTFLAGS += $(addprefix -Clink-arg=-L,$(_TC_GCC_OVERLAY_LIBS))
RUSTFLAGS += $(addprefix -Clink-arg=-Wl$(,)--rpath-link$(,),$(_TC_GCC_OVERLAY_LIBS))
endif
LDFLAGS += -L$(abspath $(TC_WORK_DIR)/$(TC_TARGET)/$(TC_LIBRARY))
LDFLAGS += -L$(abspath $(INSTALL_DIR)/$(INSTALL_PREFIX)/lib)
LDFLAGS += -Wl,--rpath-link,$(abspath $(INSTALL_DIR)/$(INSTALL_PREFIX)/lib)
LDFLAGS += -Wl,--rpath,$(abspath $(INSTALL_PREFIX)/lib)
LDFLAGS += $(TC_EXTRA_LDFLAGS)

RUSTFLAGS += -Clink-arg=-L$(abspath $(TC_WORK_DIR)/$(TC_TARGET)/$(TC_LIBRARY))
RUSTFLAGS += -Clink-arg=-L$(abspath $(INSTALL_DIR)/$(INSTALL_PREFIX)/lib)
RUSTFLAGS += -Clink-arg=-Wl,--rpath-link,$(abspath $(INSTALL_DIR)/$(INSTALL_PREFIX)/lib)
RUSTFLAGS += -Clink-arg=-Wl,--rpath,$(abspath $(INSTALL_PREFIX)/lib)
