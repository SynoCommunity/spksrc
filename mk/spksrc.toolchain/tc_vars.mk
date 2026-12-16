###############################################################################
# spksrc.toolchain/tc_vars.mk
#
# Writes what a cross build needs to know of its toolchain, in $(WORK_DIR). Builds nothing.
#
#  tc_vars.mk            what the build takes: TC_GCC, TC_TARGET, paths, versions
#  tc_vars.overlay.mk    the overlays the arch ships, and whether each is on
#  tc_vars.synology.mk   the versions Synology ships, for reference
#  tc_vars.autotools.mk  CC, CFLAGS, SYSROOT, ... for Autotools
#  tc_vars.flags.mk      the compiler and linker flags, and the toolchain's TC_EXTRA_*FLAGS
#  tc_vars.rust.mk       the Rust and Cargo environment
#  tc_vars.cmake         the CMake toolchain definitions
#  tc_vars.meson-cross   Meson's cross file
#  tc_vars.meson-native  Meson's native file, for the tools a build runs
#
# Two ways in:
#  tcvars-identity  the first three, at parse time (spksrc.common/stage0.mk)
#  tcvars           all nine, once per work dir (stage1), until TCVARS_COOKIE is removed
#
# tcvars runs, in order:
#  tcvars_msg
#  pre_tcvars_target    (override with PRE_TCVARS_TARGET)
#  tcvars_target        (override with TCVARS_TARGET)
#  post_tcvars_target   (override with POST_TCVARS_TARGET)
#
###############################################################################

COOKIE_PREFIX =

# -----------------------------------------------------------------------------
# Where the tools are
# -----------------------------------------------------------------------------
# Written as is to tc_vars.mk, so this file and the packages find a tool in the same place.
# An overlay's path is set wherever the arch ships it; the tc macro takes it only when that
# overlay is on.
TC_PATH                  = $(TC_WORK_DIR)/$(TC_TARGET)/bin/
TC_BINUTILS_OVERLAY_PATH = $(if $(strip $(_OVERLAY_BINUTILS_DIR)),$(OVERLAY_BINUTILS_BIN)/)
# The vendor gcc drivers that pass -B to the binutils shim (toolchain/overlay/binutils.mk).
TC_BINUTILS_OVERLAY_GCC_VENDOR_PATH = $(if $(strip $(_OVERLAY_BINUTILS_DIR)),$(OVERLAY_BINUTILS_GCC_VENDOR_DIR)/)
TC_GCC_OVERLAY_PATH      = $(if $(strip $(_OVERLAY_GCC_DIR)),$(firstword $(_OVERLAY_GCC_DIR))/work/install/usr/local/bin/)
# What the gcc overlay's drivers end with, empty when it is off: <target>-gcc-8.5, g++-8.5. As in
# its directory's name, not its PKG_VERS: there is no g++-8.5.0.
TC_GCC_SUFFIX            = $(if $(_OVERLAY_GCC_ON),-$(OVERLAY_GCC_VERSION))

# -----------------------------------------------------------------------------
# What CMake and Meson call each tool
# -----------------------------------------------------------------------------
# The CMake variable for a TOOLS name, CMAKE_<name> unless listed here. The build machine's
# has _FOR_BUILD appended.
_cmake_var = $(strip \
  $(if $(filter CC,$(1)),CMAKE_C_COMPILER,\
  $(if $(filter CPP CXX,$(1)),CMAKE_$(1)_COMPILER,\
  $(if $(filter LD,$(1)),CMAKE_LINKER,\
  $(if $(filter LDSHARED,$(1)),CMAKE_SHARED_LINKER_FLAGS,\
  $(if $(filter FC,$(1)),CMAKE_Fortran_COMPILER,CMAKE_$(1)))))))

# One line of Meson's [binaries], from a TOOLS name $(1) and its path $(2). Meson calls the C++
# compiler cpp, wants c beside cc and fortran for fc, and takes ldshared as a driver.
_meson_cross_entry = \
  $(if $(filter cpp,$(1)),echo "# Ref: https://mesonbuild.com/Machine-files.html#binaries" ; echo "cpp = '$(call tc,g++)'" ;,\
  $(if $(filter fc,$(1)),echo "fortran = '$(2)'" ;,\
  $(if $(filter cc,$(1)),echo "c = '$(2)'" ; echo "cc = '$(2)'" ;,\
  $(if $(filter ldshared,$(1)),echo "ldshared = '$(2) $(TC_LDSHARED_ARGS)'" ;,\
  echo "$(1) = '$(2)'" ;))))

# The same for the build machine's tools: no overlay, and no target flags on the shared link.
_meson_native_entry = \
  $(if $(filter cc,$(1)),echo "c = '$(2)'" ; echo "cc = '$(2)'" ;,\
  $(if $(filter fc,$(1)),echo "fortran = '$(2)'" ;,\
  $(if $(filter ldshared,$(1)),echo "ldshared = '$(2) -shared'" ;,\
  echo "$(1) = '$(2)'" ;)))

# Says the files are written: tcvars then does nothing.
TCVARS_COOKIE = $(WORK_DIR)/.$(COOKIE_PREFIX)stage1-tcvars_done

# -----------------------------------------------------------------------------
# What the files are made from
# -----------------------------------------------------------------------------
# The architecture's settings for CMake, Meson and Rust.
include ../../mk/spksrc.cross/env-cmake.mk
include ../../mk/spksrc.cross/env-meson.mk
include ../../mk/spksrc.cross/env-rust.mk

# Each file is written by a sub-make of this same Makefile, which must not start tcvars again.
ifeq ($(TCVARS_SUBMAKE),1)
.DEFAULT_GOAL :=
else
.DEFAULT_GOAL := tcvars
endif

# -----------------------------------------------------------------------------
# One rule per file
# -----------------------------------------------------------------------------
# <target that prints it>:<file>
TC_VAR_MAPPING_MK = \
	tc_vars:tc_vars.mk \
	tc_overlay_vars:tc_vars.overlay.mk \
	tc_synology_vars:tc_vars.synology.mk \
	tc_flags:tc_vars.flags.mk \
	tc_autotools_vars:tc_vars.autotools.mk \
	tc_rust_vars:tc_vars.rust.mk

TC_VAR_MAPPING_OTHER = \
	tc_cmake_vars:tc_vars.cmake \
	tc_meson_cross_vars:tc_vars.meson-cross \
	tc_meson_native_vars:tc_vars.meson-native

# The files by name, for the targets below or a direct 'make work/tc_vars.mk'.
TC_VARS_MK           = $(WORK_DIR)/tc_vars.mk
TC_VARS_OVERLAY_MK   = $(WORK_DIR)/tc_vars.overlay.mk
TC_VARS_SYNOLOGY_MK  = $(WORK_DIR)/tc_vars.synology.mk
TC_VARS_AUTOTOOLS_MK = $(WORK_DIR)/tc_vars.autotools.mk
TC_VARS_FLAGS_MK     = $(WORK_DIR)/tc_vars.flags.mk
TC_VARS_RUST_MK      = $(WORK_DIR)/tc_vars.rust.mk
TC_VARS_CMAKE        = $(WORK_DIR)/tc_vars.cmake
TC_VARS_MESON_CROSS  = $(WORK_DIR)/tc_vars.meson-cross
TC_VARS_MESON_NATIVE = $(WORK_DIR)/tc_vars.meson-native

# The rule: a sub-make runs the target, and what it prints is the file.
define make_tc_var_rule
$(WORK_DIR)/$(2):
	@$(MSG) "Generating $(WORK_DIR)/$(2)"
	@mkdir -p $(WORK_DIR)
	@$(MAKE) --no-print-directory \
		-f Makefile \
		TCVARS_SUBMAKE=1 \
		$(1) > $$@
endef

# The .mk files, then those of CMake and Meson.
$(foreach mapping,$(TC_VAR_MAPPING_MK),\
  $(eval $(call make_tc_var_rule,$(word 1,$(subst :, ,$(mapping))),$(word 2,$(subst :, ,$(mapping))))))
$(foreach mapping,$(TC_VAR_MAPPING_OTHER),\
  $(eval $(call make_tc_var_rule,$(word 1,$(subst :, ,$(mapping))),$(word 2,$(subst :, ,$(mapping))))))

# All of a kind at once.
.PHONY: generate_tc_vars_mk
generate_tc_vars_mk: $(foreach m,$(TC_VAR_MAPPING_MK),$(WORK_DIR)/$(word 2,$(subst :, ,$(m))))

.PHONY: generate_tc_vars_other
generate_tc_vars_other: $(foreach m,$(TC_VAR_MAPPING_OTHER),$(WORK_DIR)/$(word 2,$(subst :, ,$(m))))

# The three stage0.mk asks for at parse time: free of INSTALL_PREFIX, they need no recipe
# environment. The others do.
.PHONY: tcvars-identity
tcvars-identity: $(TC_VARS_MK) $(TC_VARS_OVERLAY_MK) $(TC_VARS_SYNOLOGY_MK)

# -----------------------------------------------------------------------------
# The pre, main and post targets
# -----------------------------------------------------------------------------
.PHONY: $(PRE_TCVARS_TARGET) $(TCVARS_TARGET) $(POST_TCVARS_TARGET)
ifeq ($(strip $(PRE_TCVARS_TARGET)),)
PRE_TCVARS_TARGET = pre_tcvars_target
else
$(PRE_TCVARS_TARGET): tcvars_msg
endif
ifeq ($(strip $(TCVARS_TARGET)),)
TCVARS_TARGET = tcvars_target
else
$(TCVARS_TARGET): $(PRE_TCVARS_TARGET)
endif
ifeq ($(strip $(POST_TCVARS_TARGET)),)
POST_TCVARS_TARGET = post_tcvars_target
else
$(POST_TCVARS_TARGET): $(TCVARS_TARGET)
endif

.PHONY: tcvars_msg
tcvars_msg:
	@$(MSG) "Generating toolchain cross-compilation configuration files for $(or $(lastword $(subst -, ,$(TC_NAME))),$(TC_ARCH))-$(TC_VERS)"

pre_tcvars_target: tcvars_msg

.PHONY: tcvars_target
tcvars_target: \
	$(TC_VARS_MK) \
	$(TC_VARS_AUTOTOOLS_MK) \
	$(TC_VARS_FLAGS_MK) \
	$(TC_VARS_RUST_MK) \
	$(TC_VARS_CMAKE) \
	$(TC_VARS_MESON_CROSS) \
	$(TC_VARS_MESON_NATIVE)

post_tcvars_target: $(TCVARS_TARGET)

# -----------------------------------------------------------------------------
# tc_vars.cmake: the CMake toolchain definitions
# -----------------------------------------------------------------------------
.PHONY: tc_cmake_vars
tc_cmake_vars:
	@echo "# the name of the target operating system" ; \
	echo "set(CMAKE_SYSTEM_NAME $(CMAKE_SYSTEM_NAME))" ; \
	echo
	@echo "# define target processor" ; \
	echo "set(CMAKE_SYSTEM_PROCESSOR $(CMAKE_SYSTEM_PROCESSOR))"
ifneq ($(strip $(CROSS_COMPILE_ARM)),)
	@echo "set(CROSS_COMPILE_ARM $(CROSS_COMPILE_ARM))"
endif
ifneq ($(strip $(CMAKE_ARCH)),)
	@echo "set(ARCH $(CMAKE_ARCH))"
endif
	@echo
	@echo "# Disable developer warnings" ; \
	echo 'set(CMAKE_SUPPRESS_DEVELOPER_WARNINGS ON CACHE BOOL "Disable developer warnings")'
	@echo
	@echo "# define toolchain location (used with CMAKE_TCVARS_FILE_PKG)" ; \
	echo "set(_CMAKE_TOOLCHAIN_LOCATION $(_CMAKE_TOOLCHAIN_LOCATION))" ; \
	echo "set(_CMAKE_TOOLCHAIN_PREFIX $(_CMAKE_TOOLCHAIN_PREFIX))" ; \
	echo
	@echo "# define cross-compilers and tools to use" ; \
	$(foreach t,$(TOOLS),\
	  printf "set(%-25s %s)\n" $(call _cmake_var,$(call tool_var,$(t))) \
	    "$(if $(filter LDSHARED,$(call tool_var,$(t))),$(TC_LDSHARED_ARGS),$(call tc,$(call tool_bin,$(t))))" ; ) \
	echo
	@echo "# define 'build' compilers and tools to use" ; \
	$(foreach t,$(TOOLS),\
	  printf "set(%-35s %s)\n" $(call _cmake_var,$(call tool_var,$(t)))_FOR_BUILD \
	    "$(if $(filter LDSHARED,$(call tool_var,$(t))),-shared,$(call native,$(call tool_bin,$(t))))" ; ) \
	echo
	@echo "# where is the target environment located" ; \
	echo "set(CMAKE_FIND_ROOT_PATH $(CMAKE_FIND_ROOT_PATH))" ; \
	echo ; \
	echo "# adjust the default behavior of the FIND_XXX() commands:" ; \
	echo "# search programs in the host environment" ; \
	echo "set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM $(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM))" ; \
	echo ; \
	echo "# search headers and libraries in the target environment" ; \
	echo "set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY $(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY))" ; \
	echo "set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE $(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE))"
	@echo ; \
	echo "# Default visibility for Docker compatibility" ; \
	echo "if(NOT DEFINED CMAKE_CXX_VISIBILITY_PRESET)" ; \
	echo "    set(CMAKE_CXX_VISIBILITY_PRESET default CACHE STRING \"Symbol visibility preset\")" ; \
	echo "endif()" ;\
	echo "if(NOT DEFINED CMAKE_C_VISIBILITY_PRESET)" ; \
	echo "    set(CMAKE_C_VISIBILITY_PRESET default CACHE STRING \"Symbol visibility preset\")" ; \
	echo "endif()"
	@echo ; \
	echo "# Rust compiler and Cargo" ; \
	echo "set(CARGO  $(CARGO_HOME)/bin/cargo)" ; \
	echo "set(RUSTC  $(CARGO_HOME)/bin/rustc)"
	@echo ; \
	echo "# Cross target triple" ; \
	echo "set(RUST_TARGET  $(RUST_TARGET))" ; \
	echo "# cargo target for Corrosion (corrosion_import_crate), which cannot infer it" ; \
	echo "set(Rust_CARGO_TARGET  \$${RUST_TARGET})" ; \
	echo ; \
	echo "# Rust linker and AR" ; \
	echo "set(RUST_LINKER  \$${CMAKE_C_COMPILER})" ; \
	echo "set(RUST_AR      \$${CMAKE_AR})" ; \
	echo ; \
	echo "# Export Rust environment for Cargo builds" ; \
	echo "set(ENV{RUSTC} \$${RUSTC})" ; \
	echo "set(ENV{CARGO} \$${CARGO})" ; \
	echo "set(ENV{CARGO_BUILD_TARGET} \$${RUST_TARGET})" ; \
	echo "set(ENV{CARGO_TARGET_$(RUST_TARGET_UENV)_LINKER} \$${RUST_LINKER})" ; \
	echo "set(ENV{CARGO_TARGET_$(RUST_TARGET_UENV)_AR} \$${RUST_AR})" ; \
	echo "set(ENV{CARGO_TARGET_$(RUST_TARGET_UENV)_RUSTFLAGS} $(if $(_OVERLAY_RUSTC_ON),,$(TC_EXTRA_RUSTFLAGS)))"

# -----------------------------------------------------------------------------
# tc_vars.meson-cross, tc_vars.meson-native: Meson's machine files
# -----------------------------------------------------------------------------
# The toolchain's own -Zunstable-options shim (spksrc.overlay/rust.mk, rustc >= 1.95), looked
# up when the files are written: the toolchain and its overlays are installed then.
_TC_RUSTC_SHIM = $(wildcard $(RUSTUP_HOME)/toolchains/$(TC_RUSTUP_TOOLCHAIN)/bin/rustc-unstable)
# Meson's rust compiler where the shim exists: plain rustc, with the option as a list.
_TC_MESON_RUST_UNSTABLE = ['$(CARGO_HOME)/bin/rustc', '-Zunstable-options']

.PHONY: tc_meson_cross_vars
tc_meson_cross_vars:
	@echo "[host_machine]" ; \
	echo "system = 'linux'" ; \
	echo "cpu_family = '$(MESON_HOST_CPU_FAMILY)'" ; \
	echo "cpu = '$(MESON_HOST_CPU)'" ; \
	echo "endian = '$(MESON_HOST_ENDIAN)'"
	@echo
	@echo "[binaries]" ; \
	$(foreach t,$(TOOLS),$(call _meson_cross_entry,$(call tool_role,$(t)),$(call tc,$(call tool_bin,$(t))))) \
	true
	@echo "cargo = '$(CARGO_HOME)/bin/cargo'" ; \
	echo "rust = $(if $(_TC_RUSTC_SHIM),$(_TC_MESON_RUST_UNSTABLE),'$(CARGO_HOME)/bin/rustc')" ; \
	echo "# find_program('rustc') hands its path to scripts that take one executable (librsvg's query-rustc.py)" ; \
	echo "rustc = '$(or $(_TC_RUSTC_SHIM),$(CARGO_HOME)/bin/rustc)'"

.PHONY: tc_meson_native_vars
tc_meson_native_vars:
	@echo "[binaries]"
	@$(foreach t,$(TOOLS),$(call _meson_native_entry,$(call tool_role,$(t)),$(call native,$(call tool_bin,$(t))))) \
	true
	@echo "g-ir-compiler = '$$(which g-ir-compiler)'" ; \
        echo "g-ir-generate = '$$(which g-ir-generate)'" ; \
        echo "g-ir-scanner = '$$(which g-ir-scanner)'"

# -----------------------------------------------------------------------------
# tc_vars.rust.mk: the Rust and Cargo environment
# -----------------------------------------------------------------------------
# Read by every cross package, so one that calls cargo itself needs no rust mk of its own.
#
# The target's flags go under names that carry its triple, never a global one, which would
# also reach the build scripts and proc-macros run on the build machine:
#  - CARGO_TARGET_<triple>_RUSTFLAGS: link args, the arch's codegen options, and
#    ADDITIONAL_RUSTFLAGS. Cargo ignores it when a global RUSTFLAGS is set. No
#    TC_EXTRA_RUSTFLAGS with the rust overlay: its target spec has them, and rustc would warn.
#  - CC_<triple>, CFLAGS_<triple>, ...: what cc-rs reads first. Not TARGET_CC, ignored on x64.
#    With underscores: dash drops hyphenated names from the environment.
#
# HOST_* is the build machine, with empty flags. Left out on x64, where both have the same
# triple: a build script that compares the two (aws-lc-sys) would compile the target's code
# with HOST_CC, and the link fails on __isoc23_* symbols no DSM glibc has.
.PHONY: tc_rust_vars
tc_rust_vars:
	@echo TC_ENV += CARGO_HOME=\"$(realpath $(CARGO_HOME))\" ; \
	echo TC_ENV += RUSTUP_HOME=\"$(realpath $(RUSTUP_HOME))\" ; \
	echo TC_ENV += RUSTUP_TOOLCHAIN=\"$(TC_RUSTUP_TOOLCHAIN)\" ; \
	echo TC_ENV += RUST_TARGET_PATH=\"$(RUSTUP_HOME)/toolchains/$(TC_RUSTUP_TOOLCHAIN)/target-spec\" ; \
	echo TC_ENV += CARGO_BUILD_TARGET=\"$(RUST_TARGET)\" ; \
	echo TC_ENV += CARGO_TARGET_$(RUST_TARGET_UENV)_AR=\"$(call tc,ar)\" ; \
	echo TC_ENV += CARGO_TARGET_$(RUST_TARGET_UENV)_LINKER=\"$(call tc,gcc)\" ; \
	echo TC_ENV += CARGO_TARGET_$(RUST_TARGET_UENV)_RUSTFLAGS=\"$(RUSTFLAGS) $(if $(_OVERLAY_RUSTC_ON),,$(TC_EXTRA_RUSTFLAGS)) $$\(ADDITIONAL_RUSTFLAGS\)\" ; \
	echo TC_ENV += CC_$(RUST_TARGET_LENV)=\"$(call tc,gcc)\" ; \
	echo TC_ENV += CXX_$(RUST_TARGET_LENV)=\"$(call tc,g++)\" ; \
	echo TC_ENV += AR_$(RUST_TARGET_LENV)=\"$(call tc,ar)\" ; \
	echo TC_ENV += RANLIB_$(RUST_TARGET_LENV)=\"$(call tc,ranlib)\" ; \
	echo TC_ENV += CFLAGS_$(RUST_TARGET_LENV)=\"$(CFLAGS) $(OVERLAY_BINUTILS_FLAG) $$\(GCC_DEBUG_FLAGS\) $$\(ADDITIONAL_CFLAGS\)\" ; \
	echo TC_ENV += CXXFLAGS_$(RUST_TARGET_LENV)=\"$(CXXFLAGS) $(OVERLAY_BINUTILS_FLAG) $$\(GCC_DEBUG_FLAGS\) $$\(ADDITIONAL_CXXFLAGS\)\"
ifneq ($(RUST_TARGET),$(RUST_BUILD_TRIPLE))
	@echo TC_ENV += HOST_CC=\"$(call native,gcc)\" ; \
	echo TC_ENV += HOST_CXX=\"$(call native,g++)\" ; \
	echo TC_ENV += HOST_AR=\"$(call native,ar)\" ; \
	echo TC_ENV += HOST_RANLIB=\"$(call native,ranlib)\" ; \
	echo TC_ENV += HOST_CFLAGS=\"\" ; \
	echo TC_ENV += HOST_CXXFLAGS=\"\"
endif
	@echo TC_ENV += CARGO_TERM_COLOR=\"$$\(_CARGO_COLOR\)\" ; \
	echo TC_ENV += CARGO_TERM_PROGRESS_WHEN=\"never\" ; \
	echo RUST_TARGET := $(RUST_TARGET) ; \
	echo TC_RUSTC := $(TC_RUSTC) ; \
	echo TC_RUSTUP_TOOLCHAIN := $(TC_RUSTUP_TOOLCHAIN) ; \
	echo "# The toolchain's rustc-unstable shim (rustc >= 1.95, JSON target), empty where it has none" ; \
	echo TC_RUSTC_SHIM := $(_TC_RUSTC_SHIM) ; \
	echo "# The release TC_RUSTUP_TOOLCHAIN resolved to when this file was written (informational)" ; \
	echo TC_RUSTC_RELEASE := $$($(CARGO_HOME)/bin/rustc +$(TC_RUSTUP_TOOLCHAIN) --version 2>/dev/null | cut -d' ' -f2)

# -----------------------------------------------------------------------------
# tc_vars.autotools.mk: the environment of a configure script
# -----------------------------------------------------------------------------
# Autoconf's host is the machine the result runs on, our target: with --host=<triple>, the bare
# CC, CFLAGS and LDFLAGS are the target's. Without them it would find /usr/bin/gcc, and
# configure a native build that looks fine.
#
# *_FOR_BUILD is the build machine, for a generator compiled and run during the build. Its
# flags are empty: it wants none of the target's. No TARGET_*: they are for a package that is
# itself a compiler, and autoconf warns about them elsewhere.
#
# The toolchain's libraries (-lrt, -latomic) go to LIBS as well as LDFLAGS: autoconf puts LIBS
# after the objects, where a package's own -Wl,--as-needed (coreutils) keeps them.
.PHONY: tc_autotools_vars
tc_autotools_vars:
	@echo TC_CONFIGURE_ARGS := --host=$(TC_TARGET) --build=i686-pc-linux ; \
	echo TC_ENV += SYSROOT=\"$(TC_WORK_DIR)/$(TC_TARGET)/$(TC_SYSROOT)\" ; \
	$(foreach t,$(TOOLS),\
	  echo TC_ENV += $(call tool_var,$(t))=\"$(call tc,$(call tool_bin,$(t)))$(if \
	       $(filter LDSHARED,$(call tool_var,$(t))), $(TC_LDSHARED_ARGS))\" ; ) \
	echo TC_ENV += CFLAGS=\"$(CFLAGS) $(OVERLAY_BINUTILS_FLAG) $$\(GCC_DEBUG_FLAGS\) $$\(ADDITIONAL_CFLAGS\)\" ; \
	echo TC_ENV += CPPFLAGS=\"$(CPPFLAGS) $$\(GCC_DEBUG_FLAGS\) $$\(ADDITIONAL_CPPFLAGS\)\" ; \
	echo TC_ENV += CXXFLAGS=\"$(CXXFLAGS) $(OVERLAY_BINUTILS_FLAG) $$\(GCC_DEBUG_FLAGS\) $$\(ADDITIONAL_CXXFLAGS\)\" ; \
	$(if $(TC_HAS_FORTRAN),echo TC_ENV += FFLAGS=\"$(FFLAGS) $(OVERLAY_BINUTILS_FLAG) $$\(GCC_DEBUG_FLAGS\) $$\(ADDITIONAL_FFLAGS\)\" ; ) \
	echo TC_ENV += LDFLAGS=\"$(LDFLAGS) $(OVERLAY_BINUTILS_FLAG) $$\(ADDITIONAL_LDFLAGS\)\" ; \
	$(if $(TC_EXTRA_LIBS),echo TC_ENV += LIBS=\"$(TC_EXTRA_LIBS)\" ; ) \
	echo TC_ENV += CC_FOR_BUILD=\"$(call native,gcc)\" ; \
	echo TC_ENV += CXX_FOR_BUILD=\"$(call native,g++)\" ; \
	echo TC_ENV += CPP_FOR_BUILD=\"$(call native,cpp)\" ; \
	echo TC_ENV += CFLAGS_FOR_BUILD=\"\" ; \
	echo TC_ENV += CXXFLAGS_FOR_BUILD=\"\" ; \
	echo TC_ENV += CPPFLAGS_FOR_BUILD=\"\" ; \
	echo TC_ENV += LDFLAGS_FOR_BUILD=\"\"

# -----------------------------------------------------------------------------
# tc_vars.flags.mk: the compiler and linker flags
# -----------------------------------------------------------------------------
# The toolchain's own first, as declared: already part of the ones below, and read again where
# the CMake and Meson files list them per language.
.PHONY: tc_flags
tc_flags:
	@echo TC_EXTRA_BUILD_FLAGS := $(TC_EXTRA_BUILD_FLAGS) ; \
	echo TC_EXTRA_CFLAGS := $(TC_EXTRA_CFLAGS) ; \
	echo TC_EXTRA_CPPFLAGS := $(TC_EXTRA_CPPFLAGS) ; \
	echo TC_EXTRA_CXXFLAGS := $(TC_EXTRA_CXXFLAGS) ; \
	echo TC_EXTRA_FFLAGS := $(TC_EXTRA_FFLAGS) ; \
	echo TC_EXTRA_LDFLAGS := $(TC_EXTRA_LDFLAGS) ; \
	echo TC_EXTRA_LIBS := $(TC_EXTRA_LIBS) ; \
	echo TC_EXTRA_RUSTFLAGS := $(if $(_OVERLAY_RUSTC_ON),,$(TC_EXTRA_RUSTFLAGS)) ; \
	echo CFLAGS := $(CFLAGS) $(OVERLAY_BINUTILS_FLAG) $$\(GCC_DEBUG_FLAGS\) $$\(ADDITIONAL_CFLAGS\) ; \
	echo CPPFLAGS := $(CPPFLAGS) $$\(GCC_DEBUG_FLAGS\) $$\(ADDITIONAL_CPPFLAGS\) ; \
	echo CXXFLAGS := $(CXXFLAGS) $(OVERLAY_BINUTILS_FLAG) $$\(GCC_DEBUG_FLAGS\) $$\(ADDITIONAL_CXXFLAGS\) ; \
	$(if $(TC_HAS_FORTRAN),echo FFLAGS := $(FFLAGS) $(OVERLAY_BINUTILS_FLAG) $$\(GCC_DEBUG_FLAGS\) $$\(ADDITIONAL_FFLAGS\) ; ) \
	echo LDFLAGS := $(LDFLAGS) $(OVERLAY_BINUTILS_FLAG) $$\(ADDITIONAL_LDFLAGS\)

# -----------------------------------------------------------------------------
# tc_vars.mk: what the build takes
# -----------------------------------------------------------------------------
# TC_GCC and TC_BINUTILS are the versions this build uses: the overlay's when it is on
# (overlay_gcc_version and overlay_binutils_version, shared with tc-capability.mk).
# TC_RUSTC is the rust overlay's, else the rustup toolchain env-rust.mk names: 'stable', or the
# release it pins for an old gcc.
# TC_KERNEL has a "+" from 4.4 on, as those kernels name themselves (EXTRAVERSION).
.PHONY: tc_vars
tc_vars:
	@echo TC_TYPE := $(TC_TYPE) ; \
	echo TC_WORK_DIR := $(TC_WORK_DIR) ; \
	echo TC_SYSROOT := $(TC_SYSROOT) ; \
	echo TC_TARGET := $(TC_TARGET) ; \
	echo TC_PREFIX := $(TC_PREFIX) ; \
	echo TC_PATH := $(TC_PATH) ; \
	echo TC_INCLUDE := $(TC_INCLUDE) ; \
	echo TC_LIBRARY := $(TC_LIBRARY) ; \
	echo TC_VERS := $(TC_VERS) ; \
	echo TC_BUILD := $(TC_BUILD) ; \
	echo TC_OS_MIN_VER := $(TC_OS_MIN_VER) ; \
	echo TC_ARCH := $(TC_ARCH) ; \
	echo TC_GCC := $(call overlay_gcc_version,$(TC_GCC)) ; \
	echo TC_GLIBC := $(TC_GLIBC) ; \
	echo TC_BINUTILS := $(call overlay_binutils_version,$(TC_BINUTILS)) ; \
	echo TC_RUSTC := $(TC_RUSTC) ; \
	echo TC_KERNEL := $(TC_KERNEL)$(if $(filter 1,$(call version_ge, $(TC_KERNEL), 4.4)),+)

# -----------------------------------------------------------------------------
# tc_vars.synology.mk: what Synology ships
# -----------------------------------------------------------------------------
# As the toolchain's Makefile declares it, overlays aside. For reference: nothing includes it.
.PHONY: tc_synology_vars
tc_synology_vars:
	@$(foreach c,BINUTILS GCC GLIBC KERNEL,echo TC_$(c)_VENDOR := $(call read_makefile_var,Makefile,TC_$(c)) ; )

# -----------------------------------------------------------------------------
# tc_vars.overlay.mk: the overlays the arch ships
# -----------------------------------------------------------------------------
# One block each, filled whether this build uses the overlay or not:
#  TC_<c>_OVERLAY_ON    TRUE or FALSE: this build uses it
#  TC_<c>_OVERLAY       its version
#  TC_<c>_OVERLAY_DIR   its directory
#  TC_<c>_OVERLAY_PATH  its bin directory, trailing slash as in TC_PATH (binutils and gcc). The
#                       tc macro (macros/tools.mk) takes it only when the overlay is on
#
# For binutils, _ON means every compile goes through it, and _RUSTC_ON the Rust link; _SHIM is
# the directory both pass to gcc's -B. TC_GCC_SUFFIX is this build's: empty with gcc off.
#
# The overlay decisions (spksrc.common/overlay.mk) read none of these names. stage0.mk only
# compares the _ON with what a run resolves, and stops a build that differs.
.PHONY: tc_overlay_vars
tc_overlay_vars:
	@echo TC_BINUTILS_OVERLAY_ON := $(if $(_OVERLAY_BINUTILS_ON),TRUE,FALSE) ; \
	echo TC_BINUTILS_OVERLAY := $(call read_makefile_var,$(firstword $(_OVERLAY_BINUTILS_DIR))/Makefile,PKG_VERS) ; \
	echo TC_BINUTILS_OVERLAY_DIR := $(firstword $(_OVERLAY_BINUTILS_DIR)) ; \
	echo TC_BINUTILS_OVERLAY_PATH := $(TC_BINUTILS_OVERLAY_PATH) ; \
	echo TC_BINUTILS_OVERLAY_SHIM := $(if $(strip $(_OVERLAY_BINUTILS_DIR)),$(OVERLAY_BINUTILS_SHIM)) ; \
	echo TC_BINUTILS_OVERLAY_GCC_VENDOR_PATH := $(TC_BINUTILS_OVERLAY_GCC_VENDOR_PATH) ; \
	echo TC_BINUTILS_OVERLAY_RUSTC_ON := $(if $(and $(filter 1,$(RUSTC_LINK_VIA_BINUTILS_OVERLAY)),$(strip $(_OVERLAY_BINUTILS_DIR))),TRUE,FALSE) ; \
	echo TC_GCC_OVERLAY_ON := $(if $(_OVERLAY_GCC_ON),TRUE,FALSE) ; \
	echo TC_GCC_OVERLAY := $(call read_makefile_var,$(firstword $(_OVERLAY_GCC_DIR))/Makefile,PKG_VERS) ; \
	echo TC_GCC_OVERLAY_DIR := $(firstword $(_OVERLAY_GCC_DIR)) ; \
	echo TC_GCC_OVERLAY_PATH := $(TC_GCC_OVERLAY_PATH) ; \
	echo TC_GCC_SUFFIX := $(TC_GCC_SUFFIX) ; \
	echo TC_RUSTC_OVERLAY_ON := $(if $(_OVERLAY_RUSTC_ON),TRUE,FALSE) ; \
	echo TC_RUSTC_OVERLAY := $(call read_makefile_var,$(firstword $(_OVERLAY_RUSTC_DIR))/Makefile,PKG_VERS) ; \
	echo TC_RUSTC_OVERLAY_DIR := $(firstword $(_OVERLAY_RUSTC_DIR))

# -----------------------------------------------------------------------------
# tcvars: write them all, once per work dir
# -----------------------------------------------------------------------------
# TC_SYSROOT has to be the sysroot the toolchain's gcc searches: every -I and -L, SYSROOT and the
# CMake find root are built on it. Checked here, once gcc exists: stage0 writes tc_vars.mk
# before that. LC_ALL=C for the DSM 5.2 gcc.
.PHONY: tcvars-sysroot-check
tcvars-sysroot-check:
	@gcc_sysroot=$$(LC_ALL=C $(TC_WORK_DIR)/$(TC_TARGET)/bin/$(TC_PREFIX)gcc -print-sysroot 2>/dev/null) ; \
	test -n "$$gcc_sysroot" && \
	  test "$$(realpath -m "$$gcc_sysroot")" = "$$(realpath -m "$(TC_WORK_DIR)/$(TC_TARGET)/$(TC_SYSROOT)")" || \
	  { echo "TC_SYSROOT = $(TC_SYSROOT) is not the sysroot $(TC_PREFIX)gcc reports: $${gcc_sysroot:-none}" >&2 ; exit 1 ; }

ifeq ($(wildcard $(TCVARS_COOKIE)),)
tcvars: overlay-binutils-warn overlay-gcc-warn overlay-rustc-warn generate_tc_vars_mk generate_tc_vars_other $(TCVARS_COOKIE)

# The check comes before the cookie: a failed one is not skipped next time.
$(TCVARS_COOKIE): tcvars-sysroot-check $(POST_TCVARS_TARGET)
	$(create_target_dir)
	@touch -f $@

else
tcvars: ;
endif
