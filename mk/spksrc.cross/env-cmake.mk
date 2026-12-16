###############################################################################
# spksrc.cross/env-cmake.mk
#
# CMake cross-compilation definitions
#
###############################################################################

# CMake reads the flags from its own generated toolchain file, so no tc_vars fragment is
# asked for here. env-default.mk adds rust for every cross package, which a Corrosion
# project needs at build time, past where the toolchain file's set(ENV{...}) reaches.
ifeq ($(filter none,$(BUILD_SYSTEM)),)
BUILD_SYSTEM += cmake
endif

# We normally build regular Release
ifeq ($(strip $(CMAKE_BUILD_TYPE)),)
  ifeq ($(strip $(GCC_DEBUG_INFO)),1)
    CMAKE_BUILD_TYPE = RelWithDebInfo
  else
    CMAKE_BUILD_TYPE = Release
  endif
endif
CONFIGURE_ARGS += -DCMAKE_BUILD_TYPE=$(CMAKE_BUILD_TYPE)

# Set the default install prefix
CONFIGURE_ARGS += -DCMAKE_INSTALL_PREFIX=$(INSTALL_PREFIX)

# Generic toolchain-file configuration
# Used for per-dependency CMAKE_TOOLCHAIN_FILE_PKG
CMAKE_TOOLCHAIN_FILE_WRK = $(WORK_DIR)/tc_vars.cmake

# DSM7 appdir
ifeq ($(call version_ge, ${TCVERSION}, 7.0),1)
CONFIGURE_ARGS += -DCMAKE_INSTALL_LOCALSTATEDIR=$(INSTALL_PREFIX_VAR)
endif

# Necessary variables for the toolchain file
# used at generation from spksrc.tc.mk that
# will define the cross-compiled environment
# for the target build
CMAKE_SYSTEM_NAME = Linux
_CMAKE_TOOLCHAIN_LOCATION = $(TC_WORK_DIR)/$(TC_TARGET)/bin/
_CMAKE_TOOLCHAIN_PREFIX = $(TC_PREFIX)
CMAKE_FIND_ROOT_PATH = $(INSTALL_DIR)$(INSTALL_PREFIX)
CMAKE_FIND_ROOT_PATH_MODE_PROGRAM = NEVER
CMAKE_FIND_ROOT_PATH_MODE_LIBRARY = ONLY
CMAKE_FIND_ROOT_PATH_MODE_INCLUDE = ONLY
CMAKE_INSTALL_RPATH = $(INSTALL_PREFIX)/lib
CMAKE_INSTALL_RPATH_USE_LINK_PATH = TRUE

# Allow building shared libraries to be manually set
ifeq ($(or $(filter -DBUILD_SHARED_LIBS%,$(CONFIGURE_ARGS)),$(strip $(BUILD_SHARED_LIBS))),)
BUILD_SHARED_LIBS = ON
endif

# Use native cmake (latest stable)
ifeq ($(strip $(USE_NATIVE_CMAKE)),1)
  BUILD_DEPENDS += native/cmake
  CMAKE_PATH = $(abspath $(CURDIR)/../../native/cmake/work-native/install/usr/local/bin)
  ENV += PATH=$(CMAKE_PATH):$$PATH
  export PATH := $(CMAKE_PATH):$(PATH)
endif

# Use ninja to build
ifeq ($(strip $(CMAKE_USE_NINJA)),)
  CMAKE_USE_NINJA = 1
endif
ifeq ($(strip $(CMAKE_USE_NINJA)),1)
  CONFIGURE_ARGS += -G Ninja
endif

# Set default X86ASM build environment
# At toolchain step variables are not yet evaluated
# resulting in inability to set in toolchain file
#
# ARM architecture may expect to be assembled with a C compiler as frontend:
#    .s is raw assembly passed to as
#    .S is assembly which expects to be preprocessed by a cpp then fed to assembler
# Setting the following for ARM may help:
#    ENV += AS=$(abspath $(CURDIR)/../../toolchain/syno-$(ARCH)-$(TCVERSION)/work/$(TC_TARGET)/bin/$(TC_PREFIX)gcc)
ifeq ($(strip $(CMAKE_USE_NASM)),1)
  # Define x86asm
  ifeq ($(findstring $(ARCH),$(i686_ARCHS) $(x64_ARCHS)),$(ARCH))
    HOST_NASM = $(shell command -v nasm 2>/dev/null)
    ENABLE_ASSEMBLY = ON
    ifneq ($(HOST_NASM),)
      ENV += AS=$(HOST_NASM)
      CMAKE_ASM_COMPILER = $(HOST_NASM)
    else
      DEPENDS += native/nasm
      NASM_PATH = $(abspath $(CURDIR)/../../native/nasm/work-native/install/usr/local/bin)
      ENV += PATH=$(NASM_PATH):$$PATH
      ENV += AS=$(NASM_PATH)/nasm
      CMAKE_ASM_COMPILER = $(NASM_PATH)/nasm
    endif
  endif
else
  CMAKE_USE_NASM = 0
endif

# set default use destdir
ifeq ($(strip $(CMAKE_USE_DESTDIR)),)
  CMAKE_USE_DESTDIR = 1
endif

# set default destdir directory
ifeq ($(strip $(CMAKE_DESTDIR)),)
  CMAKE_DESTDIR = $(INSTALL_DIR)
endif

ifeq ($(strip $(CMAKE_BASE_DIR)),)
  CMAKE_BASE_DIR = $(WORK_DIR)/$(PKG_DIR)
endif

# set default build directory
ifeq ($(strip $(BUILD_DIR)),)
  BUILD_DIR = $(CMAKE_BASE_DIR)/build
endif

# Define per arch specific common options
ifeq ($(findstring $(ARCH),$(ARMv5_ARCHS)),$(ARCH))
  CMAKE_SYSTEM_PROCESSOR = armv5
  CROSS_COMPILE_ARM = ON
endif
ifeq ($(findstring $(ARCH),$(ARMv7_ARCHS) $(ARMv7L_ARCHS)),$(ARCH))
  CMAKE_SYSTEM_PROCESSOR = armv7
  CROSS_COMPILE_ARM = ON
  CMAKE_CXX_FLAGS += -fPIC
endif
ifeq ($(findstring $(ARCH),$(ARMv8_ARCHS)),$(ARCH))
  CMAKE_SYSTEM_PROCESSOR = aarch64
  CMAKE_CXX_FLAGS += -fPIC
endif
ifeq ($(findstring $(ARCH), $(PPC_ARCHS)),$(ARCH))
  CMAKE_SYSTEM_PROCESSOR = ppc
  CMAKE_C_FLAGS += -mcpu=8548 -mhard-float -mfloat-gprs=double
endif
ifeq ($(findstring $(ARCH),$(i686_ARCHS)),$(ARCH))
  CMAKE_SYSTEM_PROCESSOR = x86
  CMAKE_ARCH = 32
endif
ifeq ($(findstring $(ARCH),$(x64_ARCHS)),$(ARCH))
  CMAKE_SYSTEM_PROCESSOR = x86_64
  CMAKE_ARCH = 64
endif
