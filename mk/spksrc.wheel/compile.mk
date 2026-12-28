###############################################################################
# spksrc.wheel/compile.mk
#
# Compile wheels for modules listed in WHEELS.
#
# Targets are executed in the following order:
#  wheel_compile_msg_target
#  pre_wheel_compile_target   (override with PRE_WHEEL_COMPILE_TARGET)
#  wheel_compile_target       (override with WHEEL_COMPILE_TARGET)
#  post_wheel_compile_target  (override with POST_WHEEL_COMPILE_TARGET)
#
# Variables:
#  WHEEL_NAME              Name of wheel to process
#  WHEEL_TYPE              Type of wheel to process (abi3, crossenv, pure)
#  WHEEL_URL               URL usually of type git+https://
#  WHEEL_VERSION           Version of wheel to process (can be empty)
#
###############################################################################

ifeq ($(WHEEL_VERSION),)
WHEEL_COMPILE_COOKIE = $(WORK_DIR)/.$(COOKIE_PREFIX)wheel_compile-$(WHEEL_NAME)_done
else
WHEEL_COMPILE_COOKIE = $(WORK_DIR)/.$(COOKIE_PREFIX)wheel_compile-$(WHEEL_NAME)-$(WHEEL_VERSION)_done
endif

##

# Define where is located the crossenv
CROSSENV_WHEEL_PATH = $(firstword $(wildcard $(WORK_DIR)/crossenv-$(WHEEL_NAME)-$(WHEEL_VERSION) $(WORK_DIR)/crossenv-$(WHEEL_NAME) $(WORK_DIR)/crossenv-default))

##

ifeq ($(strip $(PRE_WHEEL_COMPILE_TARGET)),)
PRE_WHEEL_COMPILE_TARGET = pre_wheel_compile_target
else
$(PRE_WHEEL_COMPILE_TARGET): wheel_compile_msg_target
endif
ifeq ($(strip $(WHEEL_COMPILE_TARGET)),)
WHEEL_COMPILE_TARGET = wheel_compile_target
else
$(WHEEL_COMPILE_TARGET): $(BUILD_WHEEL_COMPILE_TARGET)
endif
ifeq ($(strip $(POST_WHEEL_COMPILE_TARGET)),)
POST_WHEEL_COMPILE_TARGET = post_wheel_compile_target
else
$(POST_WHEEL_COMPILE_TARGET): $(WHEEL_COMPILE_TARGET)
endif

wheel_compile_msg_target:
	@$(MSG) "Processing wheels of $(NAME)"

pre_wheel_compile_target: wheel_compile_msg_target
ifeq ($(wildcard $(WHEELHOUSE)),)
	@$(MSG) Creating wheelhouse directory: $(WHEELHOUSE)
	@mkdir -p $(WHEELHOUSE)
endif
ifneq ($(or $(filter-out pure,$(WHEEL_TYPE)),$(filter 1 ON TRUE,$(WHEELS_OFFLINE))),)
	@$(MSG) $(MAKE) WHEEL_NAME=\"$(WHEEL_NAME)\" WHEEL_VERSION=\"$(WHEEL_VERSION)\" crossenv-$(ARCH)-$(TCVERSION)
	@MAKEFLAGS= $(MAKE) WHEEL_NAME="$(WHEEL_NAME)" WHEEL_VERSION="$(WHEEL_VERSION)" $(WHEEL_SUBMAKE_VARS) crossenv-$(ARCH)-$(TCVERSION) --no-print-directory
endif

wheel_compile_target: SHELL:=/bin/bash
wheel_compile_target: pre_wheel_compile_target
	@$(call STATUS,$(ARCH)-$(TCVERSION),wheel ($(WHEEL_NAME)==$(WHEEL_VERSION)))
ifneq ($(WHEEL_TYPE),pure)
	$(if $(wildcard $(CROSSENV_WHEEL_PATH)/build/python-cc.mk),$(eval $(file <$(CROSSENV_WHEEL_PATH)/build/python-cc.mk)))
	@$(RUNLOG_BEGIN) \
	localCFLAGS=($$(echo $(WHEELS_CFLAGS) | sed -e 's/ \[/\n\[/g' | grep -i $(WHEEL_NAME) | cut -f2 -d] | xargs)) ; \
	localLDFLAGS=($$(echo $(WHEELS_LDFLAGS) | sed -e 's/ \[/\n\[/g' | grep -i $(WHEEL_NAME) | cut -f2 -d] | xargs)) ; \
	localCPPFLAGS=($$(echo $(WHEELS_CPPFLAGS) | sed -e 's/ \[/\n\[/g' | grep -i $(WHEEL_NAME) | cut -f2 -d] | xargs)) ; \
	localCXXFLAGS=($$(echo $(WHEELS_CXXFLAGS) | sed -e 's/ \[/\n\[/g' | grep -i $(WHEEL_NAME) | cut -f2 -d] | xargs)) ; \
	$(MSG) Building Python wheel [$(WHEEL_NAME)], version: [$(WHEEL_VERSION)] \
	   $$([ "$$(echo $${localCFLAGS[@]})" ] && echo "CFLAGS=\"$${localCFLAGS[@]}\" ") \
	   $$([ "$$(echo $${localCPPFLAGS[@]})" ] && echo "CPPFLAGS=\"$${localCPPFLAGS[@]}\" ") \
	   $$([ "$$(echo $${localCXXFLAGS[@]})" ] && echo "CXXFLAGS=\"$${localCXXFLAGS[@]}\" ") \
	   $$([ "$$(echo $${localLDFLAGS[@]})" ] && echo "LDFLAGS=\"$${localLDFLAGS[@]}\" ") ; \
	REQUIREMENT=$(or $(WHEEL_URL),$(WHEEL_NAME)==$(WHEEL_VERSION)) \
	   WHEEL_NAME=$(WHEEL_NAME) \
	   WHEEL_VERSION=$(WHEEL_VERSION) \
	   ADDITIONAL_CFLAGS="-I$(PYTHON_STAGING_INSTALL_PREFIX)/$(PYTHON_INC_DIR) $${localCFLAGS[@]}" \
	   ADDITIONAL_CPPFLAGS="-I$(PYTHON_STAGING_INSTALL_PREFIX)/$(PYTHON_INC_DIR) $${localCPPFLAGS[@]}" \
	   ADDITIONAL_CXXFLAGS="-I$(PYTHON_STAGING_INSTALL_PREFIX)/$(PYTHON_INC_DIR) $${localCXXFLAGS[@]}" \
	   ADDITIONAL_LDFLAGS="$${localLDFLAGS[@]}" \
	   $(MAKE) --no-print-directory \
	   cross-compile-wheel-$(WHEEL_NAME)-$(WHEEL_VERSION) ; \
	$(call RUNLOG_END,$(WHEEL_LOG))
else ifneq ($(filter 1 ON TRUE,$(WHEELS_OFFLINE)),)
	@$(RUNLOG_BEGIN) \
	REQUIREMENT=$(or $(WHEEL_URL),$(WHEEL_NAME)==$(WHEEL_VERSION)) \
	   WHEEL_NAME=$(WHEEL_NAME) \
	   WHEEL_VERSION=$(WHEEL_VERSION) \
	   $(MAKE) --no-print-directory \
	   pure-build-wheel-$(WHEEL_NAME)-$(WHEEL_VERSION) ; \
	$(call RUNLOG_END,$(WHEEL_LOG))
else ifeq ($(filter 1 ON TRUE,$(WHEELS_OFFLINE)),)
	@echo "WARNING: Skipping building pure Python wheel [$(WHEEL_NAME)], version [$(WHEEL_VERSION)], type [$(WHEEL_TYPE)] - pure python packaging disabled"
else
	$(error No wheel to process)
endif

##
## crossenv PATH environment requires a combination of:
##   1) unique PATH variable from $(ENV) -> using merge macro + awk to dedup
##         Note: Multiple declarations of ENV += PATH=bla creates confusion in its interpretation.
##               Solution implemented fetches all PATH from ENV and combine them in reversed order.
##   2) access to maturin from crossenv/build/bin -> ${CROSSENV_PATH}/build/bin
##   3) access to crossenv/bin/cross* tools, mainly cross-pip -> ${CROSSENV_PATH}/bin
##   4) WHEELS_BUILD_ARGS supports modern -C/--config-settings options as well
##      as legacy setup.py-style tokens, which are mapped to setuptools'
##      --global-option config setting. Both pip and python -m build receive
##      the same normalized -C arguments, keeping newer pip versions working
##      after removal of --global-option/--build-option.
##
cross-compile-wheel-%: SHELL:=/bin/bash
cross-compile-wheel-%:
	@$(MSG) Cross-compiling Python wheel [$(WHEEL_NAME)], version [$(WHEEL_VERSION)], type [$(WHEEL_TYPE)]
	$(if $(wildcard $(CROSSENV_WHEEL_PATH)/build/python-cc.mk),$(eval $(file <$(CROSSENV_WHEEL_PATH)/build/python-cc.mk)))
	@. $(BASEDIR)/mk/spksrc.python/wheel-helpers.sh ; \
	. $(CROSSENV) ; \
	if [ -e "$(CROSSENV)" ] ; then \
	   export PATH=$$(echo $(CROSSENV_PATH)/cross/bin:$(CROSSENV_PATH)/build/bin:$${PATH}:$(call merge, $(ENV), PATH, :) | awk -v RS=':' '!seen[$$0]++' | paste -sd ':') ; \
	   _python_bin="$(CROSSENV_PATH)/bin/cross-python" ; \
	   wheel_select_frontend "$(WHEELS_BUILD_FRONTEND)" "$$_python_bin" "$(WHEEL_URL)" || exit 2 ; \
	   _requirement="$(REQUIREMENT)" ; \
	   wheel_find_sdist "$(WHEEL_NAME)" "$(WHEEL_VERSION)" "$(PIP_DISTRIB_DIR)" ; \
	   WHEEL_SOURCE_DIR="" ; \
	   localPATCHES=($(call wheel_patch_files,$(WHEEL_NAME))) ; \
	   if [ $${#localPATCHES[@]} -gt 0 ] && [ "$(WHEEL_TYPE)" != "build" ] && [ -z "$(WHEEL_URL)" ]; then \
	      if [ -z "$$WHEEL_SDIST" ]; then echo "ERROR: missing sdist for patching $(WHEEL_NAME)-$(WHEEL_VERSION)" >&2 ; exit 2 ; fi ; \
	      _patch_dir=$(abspath $(WORK_DIR)/patched-wheels/$(WHEEL_NAME)-$(WHEEL_VERSION)) ; \
	      sh $(BASEDIR)/mk/spksrc.wheel/patch-sdist.sh "$$WHEEL_SDIST" "$$_patch_dir" "$${localPATCHES[@]}" || exit 1 ; \
	      _requirement="$$_patch_dir" ; \
	      WHEEL_SOURCE_DIR="$$_patch_dir" ; \
	   fi ; \
	   _automeson="0" ; \
	   if [ "$(WHEELS_AUTODETECT)" != "0" ] && [ -z "$(WHEEL_URL)" ]; then \
	      _detect_source="$$WHEEL_SOURCE_DIR" ; \
	      if [ -z "$$_detect_source" ]; then \
	         if [ -d "$$_requirement" ]; then _detect_source="$$_requirement" ; \
	         else _detect_source="$$WHEEL_SDIST" ; fi ; \
	      fi ; \
	      if [ -n "$$_detect_source" ]; then \
	         wheel_detect_backend "$(WHEEL_BACKEND_SCRIPT)" "$$_detect_source" ; \
	         wheel_report_backend ; \
	         if [ "$$WHEEL_KIND" = "meson" ]; then _automeson=1; fi ; \
	         if [ $${#WHEEL_AUTO_REQS[@]} -gt 0 ] && [ "$(CROSSENV_WHEEL)" = "default" ] && [ "$(WHEEL_TYPE)" != "build" ]; then \
	            wheel_missing_reqs "$$(which build-python)" "$${WHEEL_AUTO_REQS[@]}" ; \
	            if [ $${#WHEEL_MISSING_REQS[@]} -gt 0 ]; then \
	               $(MSG) "Installing autodetected build requirements: [$${WHEEL_MISSING_REQS[*]}]" ; \
	               $$(which build-python) -m pip install --cache-dir $(PIP_CACHE_DIR) $(PIP_BASIC_OPT) $(PIP_CACHE_OPT) "$${WHEEL_MISSING_REQS[@]}" || exit 1 ; \
	            fi ; \
	            wheel_missing_reqs "$(CROSSENV_PATH)/bin/cross-python" "$${WHEEL_AUTO_REQS[@]}" ; \
	            for _req in "$${WHEEL_MISSING_REQS[@]}"; do \
	               if $(CROSSENV_PATH)/bin/cross-python -m pip install --only-binary=:all: --no-deps --cache-dir $(PIP_CACHE_DIR) $(PIP_BASIC_OPT) $(PIP_CACHE_OPT) --find-links $(WHEELHOUSE) "$$_req" >/dev/null 2>&1; then \
	                  $(MSG) "Installed autodetected cross requirement: [$$_req]" ; \
	               else \
	                  $(MSG) "Skipped autodetected cross requirement without compatible wheel: [$$_req]" ; \
	               fi ; \
	            done ; \
	         fi ; \
	      fi ; \
	   fi ; \
	   wheel_prepare_source "$(abspath $(WORK_DIR))" "$(BASEDIR)/mk/spksrc.wheel/patch-sdist.sh" "$(WHEEL_NAME)" "$(WHEEL_VERSION)" "$$WHEEL_SOURCE_DIR" || exit 1 ; \
	   $(MESON_PYTHON_CROSS_FILE_CMD) ; \
	   mapfile -t _config_args < <(wheel_config_args "$(call wheel_build_args,$(WHEEL_NAME))" "$(call wheel_config_settings,$(WHEEL_NAME))") ; \
	   _extra_args=() ; \
	   if { [ -n "$(filter [$(WHEEL_NAME)],$(WHEELS_MESON))" ] || [ "$$_automeson" = "1" ]; } && [ "$(WHEEL_TYPE)" != "build" ]; then \
	      read -r -a _extra_args <<< "$(MESON_CROSS_ARGS)" || true ; \
	   fi ; \
	   if [ -n "$(filter [$(WHEEL_NAME)],$(WHEELS_SETUPTOOLS_SCM_PRETEND_VERSION))" ]; then \
	      export SETUPTOOLS_SCM_PRETEND_VERSION="$(WHEEL_VERSION)" ; \
	   fi ; \
	   _abi3_args=() ; \
	   if [ "$(WHEEL_TYPE)" = "abi3" ]; then \
	      _abi3_args+=("-C--build-option=--py-limited-api=$(PYTHON_LIMITED_API)") ; \
	   fi ; \
	   _wheel_pkgconfig="$(call wheel_crossenv_pkgconfig,$(CROSSENV_PATH))" ; \
	   if [ "$$WHEEL_FRONTEND" = build ]; then \
	      _cmd=( "$$_python_bin" -m build --wheel --no-isolation --skip-dependency-check --outdir "$(WHEELHOUSE)" "$${_config_args[@]}" "$${_extra_args[@]}" "$${_abi3_args[@]}" "$$WHEEL_SOURCE_DIR" ) ; \
	   else \
	      _cmd=( "$$_python_bin" -m pip $(PIP_WHEEL_ARGS_CROSSENV) --no-build-isolation "$${_config_args[@]}" "$${_extra_args[@]}" "$${_abi3_args[@]}" "$$_requirement" ) ; \
	   fi ; \
	   $(MSG) "$${_cmd[*]}" ; \
	   $(RUN) \
	      _PYTHON_HOST_PLATFORM="$(TC_TARGET)" \
	      PKG_CONFIG_PATH="$${_wheel_pkgconfig}:$(STAGING_INSTALL_PREFIX)/lib/pkgconfig" \
	      PYTHONPATH=$(CROSSENV_PATH)/build/$(PYTHON_LIB_DIR)/site-packages:$${PYTHONPATH} \
	      LD_LIBRARY_PATH=$(STAGING_INSTALL_PREFIX)/lib:$${LD_LIBRARY_PATH} \
	      PATH="$(CROSSENV_PATH)/cross/bin:$(CROSSENV_PATH)/build/bin:$${PATH}" \
	      CMAKE_TOOLCHAIN_FILE=$(CMAKE_TOOLCHAIN_FILE) \
	      MESON_CROSS_FILE=$${MESON_CROSS_FILE} \
	      "$${_cmd[@]}" ; \
	else \
	   echo "ERROR: crossenv not found!" ; \
	   exit 2 ; \
	fi

pure-build-wheel-%: SHELL:=/bin/bash
pure-build-wheel-%:
	@$(MSG) Building pure Python wheel [$(WHEEL_NAME)], version [$(WHEEL_VERSION)], type [$(WHEEL_TYPE)]
	$(if $(wildcard $(CROSSENV_WHEEL_PATH)/build/python-cc.mk),$(eval $(file <$(CROSSENV_WHEEL_PATH)/build/python-cc.mk)))
	@. $(BASEDIR)/mk/spksrc.python/wheel-helpers.sh ; \
	. $(CROSSENV) ; \
	if [ -e "$(CROSSENV)" ] ; then \
	   export LD= LDSHARED= CPP= NM= CC= AS= RANLIB= CXX= AR= STRIP= OBJDUMP= OBJCOPY= READELF= CFLAGS= CPPFLAGS= CXXFLAGS= LDFLAGS= ; \
	   export PATH=$${PATH}:$(CROSSENV_PATH)/build/bin ; \
	   $(MSG) "crossenv: [$(CROSSENV)]" ; \
	   $(MSG) "python: [$$(which build-python)]" ; \
	   _python_bin=$$(which build-python) ; \
	   wheel_select_frontend "$(WHEELS_BUILD_FRONTEND)" "$$_python_bin" "$(WHEEL_URL)" || exit 2 ; \
	   _requirement="$(or $(WHEEL_URL),$(WHEEL_NAME)==$(WHEEL_VERSION))" ; \
	   wheel_find_sdist "$(WHEEL_NAME)" "$(WHEEL_VERSION)" "$(PIP_DISTRIB_DIR)" ; \
	   if [ "$(WHEELS_AUTODETECT)" != "0" ] && [ -z "$(WHEEL_URL)" ] && [ -n "$$WHEEL_SDIST" ]; then \
	      wheel_detect_backend "$(WHEEL_BACKEND_SCRIPT)" "$$WHEEL_SDIST" ; \
	      wheel_report_backend ; \
	      if [ $${#WHEEL_AUTO_REQS[@]} -gt 0 ] && [ "$(CROSSENV_WHEEL)" = "default" ]; then \
	         wheel_missing_reqs "$$_python_bin" "$${WHEEL_AUTO_REQS[@]}" ; \
	         if [ $${#WHEEL_MISSING_REQS[@]} -gt 0 ]; then \
	            $(MSG) "Installing autodetected build requirements: [$${WHEEL_MISSING_REQS[*]}]" ; \
	            "$$_python_bin" -m pip install --cache-dir $(PIP_CACHE_DIR) $(PIP_BASIC_OPT) $(PIP_CACHE_OPT) "$${WHEEL_MISSING_REQS[@]}" || exit 1 ; \
	         fi ; \
	      fi ; \
	   fi ; \
	   wheel_prepare_source "$(abspath $(WORK_DIR))" "$(BASEDIR)/mk/spksrc.wheel/patch-sdist.sh" "$(WHEEL_NAME)" "$(WHEEL_VERSION)" "" || exit 1 ; \
	   mapfile -t _config_args < <(wheel_config_args "$(call wheel_build_args,$(WHEEL_NAME))" "$(call wheel_config_settings,$(WHEEL_NAME))") ; \
	   if [ "$$WHEEL_FRONTEND" = build ]; then \
	      _cmd=( "$$_python_bin" -m build --wheel --no-isolation --skip-dependency-check --outdir "$(WHEELHOUSE)" "$${_config_args[@]}" "$$WHEEL_SOURCE_DIR" ) ; \
	   else \
	      _cmd=( "$$_python_bin" -m pip $(PIP_WHEEL_ARGS) --no-build-isolation "$${_config_args[@]}" "$$_requirement" ) ; \
	   fi ; \
	   $(MSG) "$${_cmd[*]}" ; \
	   $(RUN) "$${_cmd[@]}" ; \
	else \
	   echo "ERROR: crossenv not found!" ; \
	   exit 2 ; \
	fi

post_wheel_compile_target: $(WHEEL_COMPILE_TARGET)

ifeq ($(wildcard $(WHEEL_COMPILE_COOKIE)),)
wheel_compile: $(WHEEL_COMPILE_COOKIE)

$(WHEEL_COMPILE_COOKIE): $(POST_WHEEL_COMPILE_TARGET)
	$(create_target_dir)
	@touch -f $@
else
wheel_compile: ;
endif
