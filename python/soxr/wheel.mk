# scikit-build-core: skip nanobind stub generation, which imports the target
# extension and cannot run during cross builds (especially 32-bit and aarch64).
WHEELS_CONFIG_SETTINGS += [soxr] cmake.define.PYSOXR_STUB_GEN=OFF
WHEELS_SETUPTOOLS_SCM_PRETEND_VERSION += [soxr]
