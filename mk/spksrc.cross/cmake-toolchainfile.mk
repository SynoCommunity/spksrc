###############################################################################
# spksrc.cross/cmake-toolchainfile.mk
#
# CMake toolchain-file definitions
#
###############################################################################

# Per-dependency configuration for CMake build
CMAKE_TOOLCHAIN_FILE_NAME = $(ARCH)-toolchain.cmake
CMAKE_TOOLCHAIN_FILE_WRK = $(WORK_DIR)/tc_vars.cmake
CMAKE_TOOLCHAIN_FILE_PKG = $(BUILD_DIR)/$(CMAKE_TOOLCHAIN_FILE_NAME)


CONFIGURE_ARGS += -DCMAKE_TOOLCHAIN_FILE=$(CMAKE_TOOLCHAIN_FILE_PKG)

# Map TC_VARS_ENV definitions to filenames
TC_VARS_FILES := $(wildcard $(foreach b,$(TC_VARS_ENV),$(WORK_DIR)/tc_vars.$(b).mk))
# Include them (optional include)
-include $(TC_VARS_FILES)

# OpenSSL root for find_package(OpenSSL) (which ignores pkg-config): first dir of
# the ordered PKG_CONFIG_LIBDIR (cross-env.mk) providing libssl.so (local-first),
# else local staging.
CMAKE_OPENSSL_ROOT_DIR = $(abspath $(firstword $(foreach d,$(subst :,$(space),$(PKG_CONFIG_LIBDIR)),$(if $(wildcard $(patsubst %/lib/pkgconfig,%,$(d))/lib/libssl.so),$(patsubst %/lib/pkgconfig,%,$(d)),)) $(STAGING_INSTALL_PREFIX)))

# Meta staging roots for CMAKE_FIND_ROOT_PATH: cmake find_*() re-roots under it
# (MODE=ONLY), so meta libs (absolute) must be listed there to be found.
CMAKE_META_FIND_ROOTS = $(foreach d,$(META_PKG_CONFIG_LIBDIR),$(abspath $(patsubst %/lib/pkgconfig,%,$(d))))

# The toolchain's libraries (-lrt, -latomic) go to STANDARD_LIBRARIES, after the objects,
# not to the linker flags ahead of them (TC_EXTRA_LIBS, tc-flags.mk).
_cmake_no_tc_libs = $(if $(strip $(TC_EXTRA_LIBS)),$(filter-out $(filter -l%,$(TC_EXTRA_LDFLAGS)),$(1)),$(1))

.PHONY: $(CMAKE_TOOLCHAIN_FILE_PKG)
$(CMAKE_TOOLCHAIN_FILE_PKG):
ifeq ($(wildcard $(BUILD_DIR)),)
	@$(MSG) Creating CMake build directory: $(BUILD_DIR)
	@mkdir --parents $(BUILD_DIR)
endif
	@$(MSG) Generating $(CMAKE_TOOLCHAIN_FILE_PKG)
	@env $(ENV) $(MAKE) --no-print-directory cmake_pkg_toolchain > $(CMAKE_TOOLCHAIN_FILE_PKG) 2>/dev/null;

.PHONY: cmake_pkg_toolchain
cmake_pkg_toolchain:
	@cat $(CMAKE_TOOLCHAIN_FILE_WRK) ; \
	echo
	@echo "# Rust flags (linker, rpath, libs)" ; \
	echo "set(RUSTFLAGS" ; \
	echo "  \"-Clinker=\$${RUST_LINKER}\"" ; \
	echo $(call uniq,$(RUSTFLAGS) $(TC_EXTRA_RUSTFLAGS) $(ADDITIONAL_RUSTFLAGS)) | tr ' ' '\n' | sed -e "s/^/  \"/" -e "s/$$/\"/" ; \
	echo ")" ; \
	echo "set(ENV{RUSTFLAGS} \$${RUSTFLAGS})" ; \
	echo
ifeq ($(strip $(CMAKE_USE_NASM)),1)
ifeq ($(findstring $(ARCH),$(i686_ARCHS) $(x64_ARCHS)),$(ARCH))
	@echo "# set assembly compiler" ; \
	echo "set(ENABLE_ASSEMBLY $(ENABLE_ASSEMBLY))" ; \
	echo "set(CMAKE_ASM_COMPILER $(CMAKE_ASM_COMPILER))" ; \
	echo
endif
endif
# The TC_EXTRA_* below are in theory redundant: tc-flags.mk already folds
# TC_EXTRA_BUILD_FLAGS and each TC_EXTRA_<LANG>FLAGS into CFLAGS/CXXFLAGS/... , and
# uniq drops the duplicate. They are listed anyway, on purpose, so this file shows
# every flag source that feeds a given CMake variable in one place -- a holistic
# view -- rather than hiding half of them inside the upstream *FLAGS.
	@echo "# set default compiler flags for cross-compiling" ; \
	echo 'set(CMAKE_C_FLAGS "$(call uniq,$(CFLAGS) $(CMAKE_C_FLAGS) $(ADDITIONAL_CFLAGS) $(TC_EXTRA_CFLAGS))")' ; \
	echo 'set(CMAKE_CPP_FLAGS "$(call uniq,$(CPPFLAGS) $(CMAKE_CPP_FLAGS) $(ADDITIONAL_CPPFLAGS) $(TC_EXTRA_CPPFLAGS))")' ; \
	echo 'set(CMAKE_CXX_FLAGS "$(call uniq,$(CXXFLAGS) $(CMAKE_CXX_FLAGS) $(ADDITIONAL_CXXFLAGS) $(TC_EXTRA_CXXFLAGS))")'
ifneq ($(strip $(FFLAGS)),)
	@echo 'set(CMAKE_Fortran_FLAGS "$(call uniq,$(FFLAGS) $(CMAKE_Fortran_FLAGS) $(ADDITIONAL_FFLAGS) $(TC_EXTRA_FFLAGS))")'
endif
	@echo
ifeq ($(GCC_DEBUG_INFO),1)
	@echo "# set Debug compiler extra flags for cross-compiling (and deactivate C/C++ assert)" ; \
	echo 'set(CMAKE_C_FLAGS_DEBUG $(strip "$(GCC_DEBUG_FLAGS) -DNDEBUG") CACHE STRING "Debug C flags" FORCE)' ; \
	echo 'set(CMAKE_CPP_FLAGS_DEBUG $(strip "$(GCC_DEBUG_FLAGS) -DNDEBUG") CACHE STRING "Debug CPP flags" FORCE)' ; \
	echo 'set(CMAKE_CXX_FLAGS_DEBUG $(strip "$(GCC_DEBUG_FLAGS) -DNDEBUG") CACHE STRING "Debug CXX flags" FORCE)'
ifneq ($(strip $(FFLAGS)),)
	@echo 'set(CMAKE_Fortran_FLAGS_DEBUG $(strip "$(GCC_DEBUG_FLAGS) -DNDEBUG") CACHE STRING "Debug Fortran flags" FORCE)'
endif
	@echo
endif
ifneq ($(strip $(CMAKE_DISABLE_EXE_LINKER_FLAGS)),1)
	@echo 'set(CMAKE_EXE_LINKER_FLAGS "$(call uniq,$(call _cmake_no_tc_libs,$(LDFLAGS)) $(CMAKE_EXE_LINKER_FLAGS) $(ADDITIONAL_LDFLAGS) $(call _cmake_no_tc_libs,$(TC_EXTRA_LDFLAGS)))")'
endif
	@echo 'set(CMAKE_SHARED_LINKER_FLAGS "$(call uniq,$(call _cmake_no_tc_libs,$(LDFLAGS)) $(CMAKE_SHARED_LINKER_FLAGS) $(ADDITIONAL_LDFLAGS) $(call _cmake_no_tc_libs,$(TC_EXTRA_LDFLAGS)))")' ; \
	echo 'set(CMAKE_MODULE_LINKER_FLAGS "$(call uniq,$(call _cmake_no_tc_libs,$(LDFLAGS)) $(CMAKE_MODULE_LINKER_FLAGS) $(ADDITIONAL_LDFLAGS) $(call _cmake_no_tc_libs,$(TC_EXTRA_LDFLAGS)))")' ; \
	echo
ifneq ($(strip $(TC_EXTRA_LIBS)),)
	@echo "# the toolchain's libraries, after the objects and only where called" ; \
	echo 'set(CMAKE_C_STANDARD_LIBRARIES_INIT "$(TC_EXTRA_LIBS)")' ; \
	echo 'set(CMAKE_CXX_STANDARD_LIBRARIES_INIT "$(TC_EXTRA_LIBS)")' ; \
	echo
endif
ifneq ($(strip $(BUILD_SHARED_LIBS)),)
	@echo "# build shared library" ; \
	echo "set(BUILD_SHARED_LIBS $(BUILD_SHARED_LIBS))"
endif
	@echo "# define library rpath" ; \
	echo "set(CMAKE_INSTALL_RPATH $(subst $() $(),:,$(CMAKE_INSTALL_RPATH)))" ; \
	echo "set(CMAKE_INSTALL_RPATH_USE_LINK_PATH $(CMAKE_INSTALL_RPATH_USE_LINK_PATH))" ; \
	echo
	@echo "# set pkg-config path" ; \
	echo 'set(ENV{PKG_CONFIG_LIBDIR} "$(subst $(space),:,$(abspath $(subst :,$(space),$(PKG_CONFIG_LIBDIR))))")'
	@echo "# OpenSSL root (find_package(OpenSSL) ignores pkg-config)" ; \
	echo 'set(OPENSSL_ROOT_DIR "$(CMAKE_OPENSSL_ROOT_DIR)")'
ifneq ($(strip $(CMAKE_META_FIND_ROOTS)),)
	@echo "# meta staging roots for find_library/find_path/find_package" ; \
	$(foreach r,$(CMAKE_META_FIND_ROOTS),echo 'list(APPEND CMAKE_FIND_ROOT_PATH "$(r)")' ;)
endif
# The toolchain's sysroot, last: what glibc itself provides -- libm, libc, sys/epoll.h --
# which a find_library/find_path re-rooted to the staging alone (MODE ONLY) never sees,
# returning NOTFOUND while the build goes on. After the staging and the metas, so what is
# built here still wins.
	@echo "# toolchain sysroot, last: glibc's own libraries and headers" ; \
	echo 'list(APPEND CMAKE_FIND_ROOT_PATH "$(abspath $(TC_WORK_DIR)/$(TC_TARGET)/$(TC_SYSROOT))")'
