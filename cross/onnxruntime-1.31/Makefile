PKG_NAME = onnxruntime
PKG_VERS = 1.31.0
PKG_EXT = tar.gz
PKG_DIST_NAME = v$(PKG_VERS).$(PKG_EXT)
PKG_DIST_SITE = https://github.com/microsoft/onnxruntime/archive/refs/tags
PKG_DIST_FILE = $(PKG_NAME)-$(PKG_VERS).$(PKG_EXT)
PKG_DIR = $(PKG_NAME)-$(PKG_VERS)

HOMEPAGE = https://onnxruntime.ai
COMMENT  = Cross-platform inference engine for ONNX machine learning models.
LICENSE  = MIT

# ONNX Runtime 1.31 needs GCC 11.1 or later
REQUIRED_MIN_DSM = 7.2

# CMake fetches the dependencies pinned in cmake/deps.txt, checks their SHA-1s, and patches seven of them. It would skip
# the patches with FETCHCONTENT_SOURCE_DIR_<NAME>.
CMAKE_SOURCE_DIR = $(WORK_DIR)/$(PKG_DIR)/cmake
CONFIGURE_ARGS += -DBUILD_SHARED_LIBS=OFF -DCMAKE_POSITION_INDEPENDENT_CODE=ON
CONFIGURE_ARGS += -Donnxruntime_BUILD_SHARED_LIB=OFF -Donnxruntime_BUILD_UNIT_TESTS=OFF -Donnxruntime_USE_TELEMETRY=OFF
CONFIGURE_ARGS += -Donnxruntime_DISABLE_ML_OPS=ON -Donnxruntime_DISABLE_GENERATION_OPS=ON -Donnxruntime_DISABLE_SPARSE_TENSORS=ON
CONFIGURE_ARGS += -Donnxruntime_DISABLE_OPTIONAL_TYPE=ON -Donnxruntime_DISABLE_FLOAT8_TYPES=ON -Donnxruntime_DISABLE_FLOAT4_TYPES=ON
CONFIGURE_ARGS += -Donnxruntime_DISABLE_STRING_TYPE=ON -Donnxruntime_DISABLE_EXTERNAL_INITIALIZERS=ON
CONFIGURE_ARGS += -Donnxruntime_DISABLE_DEVICE_DISCOVERY=ON -Donnxruntime_CLIENT_PACKAGE_BUILD=ON

# ort links re2, which the default target doesn't build
COMPILE_ARGS = all re2
INSTALL_TARGET = onnxruntime_install

include ../../mk/spksrc.cross-cmake.mk

# The static libraries are only linked into other packages, which find them by their paths in the build directory.
.PHONY: onnxruntime_install
onnxruntime_install:
	@install -d $(STAGING_INSTALL_PREFIX)/lib/onnxruntime
	@cd $(BUILD_DIR) && find . -name '*.a' -exec cp --parents -t $(STAGING_INSTALL_PREFIX)/lib/onnxruntime/ {} +
