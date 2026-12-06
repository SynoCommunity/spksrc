###############################################################################
# spksrc.rules/overlay.mk
#
# make overlay / overlay-<arch>-<tcvers>: what each overlay resolves to, in detail.
# overlay-brief: the same in two lines, which an arch build starts with (supported.mk).
# The decisions themselves are in spksrc.common/overlay.mk; this file only reports them.
# Included by supported.mk.
###############################################################################

# A component's shipped versions ($(1) BINUTILS/GCC, $(2) its dir name); rust's, per gcc it
# was built with; the gcc the selected rust was built with, and the one this build uses.
_ovl_versions  = $(patsubst $(_OVERLAY_TC)_$(2)-%,%,$(notdir $(_OVERLAY_$(1)_ANY)))
_ovl_rust_gccs = $(sort $(foreach d,$(notdir $(_OVERLAY_RUSTC_ANY)),$(lastword $(subst _gcc-, ,$(d)))))
_ovl_rust_vers = $(sort $(foreach d,$(filter %_gcc-$(1),$(notdir $(_OVERLAY_RUSTC_ANY))),$(firstword $(subst _gcc-, ,$(patsubst $(_OVERLAY_TC)_rust-%,%,$(d))))))
_ovl_rust_gcc  = $(lastword $(subst _gcc-, ,$(notdir $(firstword $(_OVERLAY_RUSTC_DIR)))))
_ovl_rust_pool = $(if $(_OVERLAY_GCC_ON),$(OVERLAY_GCC_VERSION),$(TC_GCC))
_ovl_any       = $(strip $(_OVERLAY_BINUTILS_ANY)$(_OVERLAY_GCC_ANY)$(_OVERLAY_RUSTC_ANY))

# How the version came about: the newest shipped unless OVERLAY_<C>_VERSION names one.
_ovl_how       = $(if $(_OVERLAY_$(1)_VERSION_DEFAULTED),newest shipped (OVERLAY_$(1)_VERSION not set),asked by OVERLAY_$(1)_VERSION=$(OVERLAY_$(1)_VERSION))

# The work dir's tc_vars.overlay.mk against this run: stage0.mk stops a build that differs.
_ovl_workdir   = $(if $(_TC_VARS_OVERLAY_EXISTED),$(if $(_TC_VARS_OVERLAY_CHANGED),$(C_RED)tc_vars.overlay.mk was made with $(foreach c,$(_TC_VARS_OVERLAY_CHANGED),$(call lower,$(c)) $(if $(filter TRUE,$(TC_OVERLAY_$(c)_ON)),ON,OFF)) -- this run differs: make clean first$(C_RESET),$(C_GREEN)tc_vars.overlay.mk matches this run$(C_RESET)),$(C_DIM)no tc_vars.overlay.mk yet: written by the first build$(C_RESET))

# The toolchain a build compiles with, as the floors see it.
_ovl_toolchain = gcc $(TC_GCC)$(if $(_OVERLAY_GCC_ON),$(if $(TC_GCC_VENDOR), (overlay$(,) vendor $(TC_GCC_VENDOR)), (overlay))) · glibc $(TC_GLIBC) · kernel $(TC_KERNEL)

# Rows of the detailed report. $(1) component, $(2) state, $(3) colour, $(4) version used,
# $(5) switch, $(6) shipped. A note under a component; an indented detail line.
_ovl_row       = printf "      %-10s %s%-5s%s  %-7s %-24s %s\n" "$(1)" "$(3)" "$(2)" "$(C_RESET)" "$(4)" "$(5)" "$(6)"
_ovl_detail    = printf "                        %s\n"
_ovl_note      = printf "                        %s! %s%s\n" "$(C_YELLOW)" "$(1)" "$(C_RESET)"

define _overlay_component
@$(call _ovl_row,$(2),$(if $(_OVERLAY_$(1)_ON),ON,off),$(if $(_OVERLAY_$(1)_ON),$(C_GREEN),$(C_DIM)),$(if $(_OVERLAY_$(1)_ON),$(OVERLAY_$(1)_VERSION),-),OVERLAY_$(1)=$(strip $(OVERLAY_$(1))),$(or $(call _ovl_versions,$(1),$(2)),none))
@$(if $(_OVERLAY_$(1)_ON),$(_ovl_detail) "version: $(call _ovl_how,$(1))" ;)
endef

.PHONY: overlay
overlay:
	@printf "===>  %s%s%s · %s · overlays\n" "$(C_BOLD)" "$(NAME)" "$(C_RESET)" "$(ARCH)-$(TCVERSION)"
ifeq ($(_ovl_any),)
	@printf "      %snone shipped for this arch%s\n" "$(C_DIM)" "$(C_RESET)"
else
	@printf "      %-10s %-21s %s\n" "work dir" "$(notdir $(WORK_DIR))" "$(_ovl_workdir)"
	@printf "      %-10s %s\n" "toolchain" "$(_ovl_toolchain)"
	@echo
	@printf "      %s%-10s %-5s  %-7s %-24s %s%s\n" "$(C_DIM)" "component" "state" "used" "switch" "shipped for this arch" "$(C_RESET)"
	$(call _overlay_component,BINUTILS,binutils)
	@$(if $(_OVERLAY_BINUTILS_ON),$(if $(call is_true,$(OVERLAY_BINUTILS)),,$(call _ovl_note,ON for the gcc overlay: gcc 8.5 drives its as/ld) ;))
	@$(if $(OVERLAY_BINUTILS_MISSING),$(call _ovl_note,requested but this arch ships none) ;)
	@$(if $(OVERLAY_BINUTILS_VERSION_MISSING),$(call _ovl_note,binutils $(OVERLAY_BINUTILS_VERSION) is not shipped here) ;)
	$(call _overlay_component,GCC,gcc)
	@$(if $(OVERLAY_GCC_VERSION_MISSING),$(call _ovl_note,gcc $(OVERLAY_GCC_VERSION) is not shipped here) ;)
	@$(if $(OVERLAY_GCC_NO_BINUTILS),$(call _ovl_note,asked without a binutils overlay to drive it: vendor gcc kept) ;)
	@$(call _ovl_row,rustc,$(if $(_OVERLAY_RUSTC_ON),ON,off),$(if $(_OVERLAY_RUSTC_ON),$(C_GREEN),$(C_DIM)),$(if $(_OVERLAY_RUSTC_ON),$(OVERLAY_RUSTC_VERSION),-),OVERLAY_RUSTC=$(strip $(OVERLAY_RUSTC)),$(if $(_ovl_rust_gccs),built with gcc $(firstword $(_ovl_rust_gccs)): $(call _ovl_rust_vers,$(firstword $(_ovl_rust_gccs)))$(if $(_OVERLAY_RUSTC_ON),$(if $(filter $(firstword $(_ovl_rust_gccs)),$(_ovl_rust_gcc)), ◄ used)),none))
	@$(foreach g,$(wordlist 2,9,$(_ovl_rust_gccs)),printf "      %-10s %-5s  %-7s %-24s %s\n" "" "" "" "" "built with gcc $(g): $(call _ovl_rust_vers,$(g))$(if $(_OVERLAY_RUSTC_ON),$(if $(filter $(g),$(_ovl_rust_gcc)), ◄ used))" ;) true
	@$(if $(_OVERLAY_RUSTC_ON),$(_ovl_detail) "version: $(if $(_OVERLAY_RUSTC_VERSION_DEFAULTED),newest built with gcc $(_ovl_rust_pool)$(,) the gcc in use (OVERLAY_RUSTC_VERSION not set),asked by OVERLAY_RUSTC_VERSION=$(OVERLAY_RUSTC_VERSION))" ;)
	@$(_ovl_detail) "link:    binutils $(if $(filter 1,$(RUSTC_LINK_VIA_BINUTILS_OVERLAY)),$(OVERLAY_BINUTILS_VERSION) overlay,$(call read_makefile_var,$(_TC_CAP_MK),TC_BINUTILS) vendor) (RUSTC_LINK_VIA_BINUTILS_OVERLAY=$(or $(strip $(RUSTC_LINK_VIA_BINUTILS_OVERLAY)),0))"
	@$(if $(OVERLAY_RUSTC_VERSION_MISSING),$(call _ovl_note,no rust $(OVERLAY_RUSTC_VERSION) built with gcc $(_ovl_rust_pool)$(,) the gcc this build uses) ;)
	@$(if $(OVERLAY_RUSTC_GCC_FALLBACK),$(call _ovl_note,none built with the gcc overlay: the one built with the vendor gcc is taken) ;)
endif

overlay-%:
	@$(MAKE) --no-print-directory overlay \
	    ARCH=$(firstword $(subst -, ,$*)) TCVERSION=$(lastword $(subst -, ,$*))

# The two lines an arch build starts with: the toolchain, then each overlay -- green when on,
# grey when off, yellow for a fallback, red when the work dir would stop the build.
_ovl_brief_c   = $(if $(_OVERLAY_$(1)_ANY),$(if $(_OVERLAY_$(1)_ON),$(C_GREEN)$(2)~$(OVERLAY_$(1)_VERSION)$(C_RESET),$(C_DIM)$(2)~off$(C_RESET)))
_ovl_brief_r   = $(if $(_OVERLAY_RUSTC_ANY),$(if $(_OVERLAY_RUSTC_ON),$(if $(OVERLAY_RUSTC_GCC_FALLBACK),$(C_YELLOW)rustc~$(OVERLAY_RUSTC_VERSION)~(built~with~vendor~gcc~$(_ovl_rust_gcc))$(C_RESET),$(C_GREEN)rustc~$(OVERLAY_RUSTC_VERSION)$(C_RESET)),$(C_DIM)rustc~off$(C_RESET)))
_ovl_brief_x   = $(if $(_TC_VARS_OVERLAY_CHANGED),$(C_RED)work~dir~made~with~other~overlays:~make~clean$(C_RESET)) $(if $(OVERLAY_BINUTILS_MISSING)$(OVERLAY_BINUTILS_VERSION_MISSING)$(OVERLAY_GCC_VERSION_MISSING)$(OVERLAY_GCC_NO_BINUTILS)$(OVERLAY_RUSTC_VERSION_MISSING),$(C_YELLOW)!~a~requested~overlay~is~not~shipped$(C_RESET))
_ovl_brief    = $(subst ~, ,$(subst $(space), · ,$(strip $(call _ovl_brief_c,BINUTILS,binutils) $(call _ovl_brief_c,GCC,gcc) $(_ovl_brief_r) $(_ovl_brief_x))))

.PHONY: overlay-brief
overlay-brief:
	@printf "===>  %s%s%s %s   %s\n" "$(C_BOLD)" "$(NAME)" "$(C_RESET)" "$(ARCH)-$(TCVERSION)" "$(_ovl_toolchain)"
ifeq ($(_ovl_any),)
	@printf "===>  %-10s %snone for this arch%s\n" "overlays" "$(C_DIM)" "$(C_RESET)"
else
	@printf "===>  %-10s %s   %sdetails: make overlay-%s%s\n" "overlays" "$(_ovl_brief)" "$(C_DIM)" "$(ARCH)-$(TCVERSION)" "$(C_RESET)"
endif
