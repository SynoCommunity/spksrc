###############################################################################
# spksrc.rules/status.mk
#
# Build status tracking: a placeholder target that records already-processed
# dependencies while walking the dependency tree, to avoid repeating them in
# $(STATUS_LOG).
#
# Targets are executed in the following order:
#  pre_status_target    (override with PRE_STATUS_TARGET)
#  status_target        (override with STATUS_TARGET)
#  post_status_target   (override with POST_STATUS_TARGET)
###############################################################################

STATUS_COOKIE = $(WORK_DIR)/.$(COOKIE_PREFIX)status_done

ifeq ($(strip $(PRE_STATUS_TARGET)),)
PRE_STATUS_TARGET = pre_status_target
else
$(PRE_STATUS_TARGET): status_msg
endif
ifeq ($(strip $(STATUS_TARGET)),)
STATUS_TARGET = status_target
else
$(STATUS_TARGET): $(PRE_STATUS_TARGET)
endif
ifeq ($(strip $(POST_STATUS_TARGET)),)
POST_STATUS_TARGET = post_status_target
else
$(POST_STATUS_TARGET): $(STATUS_TARGET)
endif

.PHONY: status
.PHONY: $(PRE_STATUS_TARGET) $(STATUS_TARGET) $(POST_STATUS_TARGET)

# syno-qoriq-6.2.4_rust-1.82_gcc-4.9.3: arch qoriq-6.2.4, overlay rust-1.82 for gcc-4.9.3
_STATUS_TC_DIR  = $(notdir $(CURDIR))
_STATUS_TC_ARCH = $(patsubst syno-%,%,$(firstword $(subst _, ,$(_STATUS_TC_DIR))))
_STATUS_OVERLAY = $(subst _gcc-, for gcc-,$(filter-out $(_STATUS_TC_DIR),$(patsubst syno-$(_STATUS_TC_ARCH)_%,%,$(_STATUS_TC_DIR))))

pre_status_target:

status_target:  $(PRE_STATUS_TARGET)
ifeq ($(call tree),native)
	@$(MSG) $$(printf "%s MAKELEVEL: %02d, PARALLEL_MAKE: %s, ARCH: %s, NAME: %s\n" "$$(date +%Y%m%d-%H%M%S)" $(MAKELEVEL) "$(PARALLEL_MAKE)" "native" "$(NAME)") | tee --append $(STATUS_LOGS)
else ifneq ($(filter toolchain overlay,$(call tree)),)
	@# From the directory name: TC_NAME/TC_ARCH cannot tell, a consumer sets no TC_NAME and on
	@# the generic toolchains TC_ARCH is the reference model (rtd1296, apollolake).
	@$(MSG) $$(printf "%s MAKELEVEL: %02d, PARALLEL_MAKE: %s, ARCH: %s, NAME: %s\n" "$$(date +%Y%m%d-%H%M%S)" $(MAKELEVEL) "$(PARALLEL_MAKE)" "$(_STATUS_TC_ARCH)" "$(call tree)$(if $(_STATUS_OVERLAY), ($(_STATUS_OVERLAY))$(if $(filter $(_STATUS_TC_DIR),$(_STATUS_ACTIVE)), [ACTIVE]))") | tee --append $(STATUS_LOGS)
else ifeq ($(call tree),toolkit)
	@$(MSG) $$(printf "%s MAKELEVEL: %02d, PARALLEL_MAKE: %s, ARCH: %s, NAME: %s\n" "$$(date +%Y%m%d-%H%M%S)" $(MAKELEVEL) "$(PARALLEL_MAKE)" "$(lastword $(subst -, ,$(TK_NAME)))-$(TK_VERS)" "toolkit") | tee --append $(STATUS_LOGS)
else ifeq ($(call tree),kernel)
	@$(MSG) $$(printf "%s MAKELEVEL: %02d, PARALLEL_MAKE: %s, ARCH: %s, NAME: %s\n" "$$(date +%Y%m%d-%H%M%S)" $(MAKELEVEL) "$(PARALLEL_MAKE)" "$(lastword $(subst -, ,$(KERNEL_NAME)))-$(KERNEL_VERS)" "kernel") | tee --append $(STATUS_LOGS)
else
	@$(MSG) $$(printf "%s MAKELEVEL: %02d, PARALLEL_MAKE: %s, ARCH: %s, NAME: %s\n" "$$(date +%Y%m%d-%H%M%S)" $(MAKELEVEL) "$(PARALLEL_MAKE)" "$(ARCH)-$(TCVERSION)" "$(NAME)") | tee --append $(STATUS_LOGS)
endif

post_status_target: $(STATUS_TARGET)

ifeq ($(wildcard $(STATUS_COOKIE)),)
status: $(STATUS_COOKIE)

$(STATUS_COOKIE): $(POST_STATUS_TARGET)
	$(create_target_dir)
	@touch -f $@
else
status: ;
endif

