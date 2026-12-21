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
_ovl_rust_pool_vers = $(if $(filter $(1),$(_ovl_rust_gcc)),$(call _ovl_newest,RUSTC,$(call _ovl_rust_vers,$(1))),$(call _ovl_rust_vers,$(1)))
_ovl_rust_pool = $(if $(_OVERLAY_GCC_ON),$(OVERLAY_GCC_VERSION),$(TC_GCC))
_ovl_any       = $(strip $(_OVERLAY_BINUTILS_ANY)$(_OVERLAY_GCC_ANY)$(_OVERLAY_RUSTC_ANY))

# The version switch as this run has it: [default] takes the newest, which the shipped
# column marks (newest) -- $(call _ovl_newest,<C>,<versions>) marks it among them.
_ovl_vswitch   = OVERLAY_$(1)_VERSION=$(if $(_OVERLAY_$(1)_VERSION_DEFAULTED),[default],$(OVERLAY_$(1)_VERSION))
_ovl_newest    = $(foreach v,$(2),$(v)$(if $(and $(or $(_OVERLAY_$(1)_ON),$(_ovl_na_$(1))),$(_OVERLAY_$(1)_VERSION_DEFAULTED),$(filter $(v),$(OVERLAY_$(1)_VERSION))), (newest)))

# The work dir's tc_vars.overlay.mk against this run: stage0.mk stops a build that differs.
_ovl_workdir   = $(if $(_TC_VARS_OVERLAY_EXISTED),$(if $(_TC_VARS_OVERLAY_CHANGED),$(C_RED)tc_vars.overlay.mk was made with $(foreach c,$(_TC_VARS_OVERLAY_CHANGED),$(call lower,$(c)) $(if $(filter TRUE,$(TC_OVERLAY_$(c)_ON)),ON,OFF)) -- this run differs: make clean first$(C_RESET),$(C_GREEN)tc_vars.overlay.mk matches this run$(C_RESET)),$(C_DIM)no tc_vars.overlay.mk yet: written by the first build$(C_RESET))

# The toolchain a build compiles with, as the floors see it, on one line for overlay and
# check alike: what an overlay provides in bold. gcc only where a build takes the overlay's
# (TC_GCC no longer the vendor's, TC_GCC_VENDOR), binutils and rustc whenever theirs is on.
_ovl_b         = $(if $(1),$(C_BOLD)$(2)$(C_RESET),$(2))
_ovl_gcc_used  = $(and $(TC_GCC_VENDOR),$(filter-out $(TC_GCC_VENDOR),$(TC_GCC)))
# The gcc overlay asked for and shipped, but off for package builds (spksrc.common/overlay.mk):
# N/A, grey, with the switch as asked.
_ovl_na_GCC    = $(if $(call is_true,$(OVERLAY_GCC_ASKED)),$(if $(_OVERLAY_GCC_ON),,$(if $(_OVERLAY_GCC_ANY),1)))
# The build-start line keeps the first three: its overlays line gives the rest.
_ovl_tc_base   = $(call _ovl_b,$(_ovl_gcc_used),gcc $(TC_GCC)) · glibc $(TC_GLIBC) · kernel $(TC_KERNEL)
_ovl_toolchain = $(_ovl_tc_base)$(if $(TC_BINUTILS), · $(call _ovl_b,$(_OVERLAY_BINUTILS_ON),binutils $(TC_BINUTILS)))$(if $(filter-out stable,$(TC_RUSTC)), · $(call _ovl_b,$(_OVERLAY_RUSTC_ON),rustc $(TC_RUSTC)))

# Rows of the detailed report. $(1) component, $(2) state, $(3) colour, $(4) version used,
# $(5) switch, $(6) shipped. A further switch under a component, and what it gives; a note,
# under the switches.
_ovl_row       = printf "      %-10s %s%-5s%s  %-7s %-36s %s\n" "$(1)" "$(3)" "$(2)" "$(C_RESET)" "$(4)" "$(5)" "$(6)"
_ovl_sub       = printf "      %-10s %-5s  %-7s $(if $(2),%-36s %s,%s)\n" "" "" "" "$(1)"$(if $(2), "$(2)")
_ovl_note      = printf "                                %s! %s%s\n" "$(C_YELLOW)" "$(1)" "$(C_RESET)"

define _overlay_component
@$(call _ovl_row,$(2),$(if $(_ovl_na_$(1)),N/A,$(if $(_OVERLAY_$(1)_ON),ON,OFF)),$(if $(and $(_OVERLAY_$(1)_ON),$(if $(_ovl_na_$(1)),,1)),$(C_GREEN),$(C_DIM)),$(if $(and $(_OVERLAY_$(1)_ON),$(if $(_ovl_na_$(1)),,1)),$(OVERLAY_$(1)_VERSION),-),OVERLAY_$(1)=$(strip $(if $(_ovl_na_$(1)),$(OVERLAY_$(1)_ASKED),$(OVERLAY_$(1)))),$(or $(call _ovl_newest,$(1),$(call _ovl_versions,$(1),$(2))),none))
@$(if $(or $(_OVERLAY_$(1)_ON),$(_ovl_na_$(1)),$(OVERLAY_$(1)_VERSION_MISSING)),$(call _ovl_sub,$(call _ovl_vswitch,$(1))) ;)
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
	@printf "      %s%-10s %-5s  %-7s %-36s %s%s\n" "$(C_DIM)" "component" "state" "used" "switch" "shipped for this arch" "$(C_RESET)"
	$(call _overlay_component,BINUTILS,binutils)
	@$(if $(_OVERLAY_BINUTILS_ON),$(if $(call is_true,$(OVERLAY_BINUTILS)),,$(call _ovl_note,ON for the gcc overlay: gcc 8.5 drives its as/ld) ;))
	@$(if $(OVERLAY_BINUTILS_MISSING),$(call _ovl_note,requested but this arch ships none) ;)
	@$(if $(OVERLAY_BINUTILS_VERSION_MISSING),$(call _ovl_note,binutils $(OVERLAY_BINUTILS_VERSION) is not available) ;)
	$(call _overlay_component,GCC,gcc)
	@$(if $(OVERLAY_GCC_VERSION_MISSING),$(call _ovl_note,gcc $(OVERLAY_GCC_VERSION) is not available) ;)
	@$(if $(OVERLAY_GCC_NO_BINUTILS),$(call _ovl_note,asked without a binutils overlay to drive it: vendor gcc kept) ;)
	@$(call _ovl_row,rustc,$(if $(_OVERLAY_RUSTC_ON),ON,OFF),$(if $(_OVERLAY_RUSTC_ON),$(C_GREEN),$(C_DIM)),$(if $(_OVERLAY_RUSTC_ON),$(OVERLAY_RUSTC_VERSION),-),OVERLAY_RUSTC=$(strip $(OVERLAY_RUSTC)),$(if $(_ovl_rust_gccs),gcc $(firstword $(_ovl_rust_gccs)): $(call _ovl_rust_pool_vers,$(firstword $(_ovl_rust_gccs)))$(if $(_OVERLAY_RUSTC_ON),$(if $(filter $(firstword $(_ovl_rust_gccs)),$(_ovl_rust_gcc)), ◄ used)),none))
	@$(foreach g,$(wordlist 2,9,$(_ovl_rust_gccs)),$(call _ovl_sub,,gcc $(g): $(call _ovl_rust_pool_vers,$(g))$(if $(_OVERLAY_RUSTC_ON),$(if $(filter $(g),$(_ovl_rust_gcc)), ◄ used))) ;) true
	@$(if $(or $(_OVERLAY_RUSTC_ON),$(OVERLAY_RUSTC_VERSION_MISSING)),$(call _ovl_sub,$(call _ovl_vswitch,RUSTC)) ;)
	@$(call _ovl_sub,RUSTC_LINK_VIA_BINUTILS_OVERLAY=$(or $(strip $(RUSTC_LINK_VIA_BINUTILS_OVERLAY)),0),binutils $(if $(filter 1,$(RUSTC_LINK_VIA_BINUTILS_OVERLAY)),$(OVERLAY_BINUTILS_VERSION) overlay,$(call read_makefile_var,$(_TC_CAP_MK),TC_BINUTILS) vendor))
	@$(if $(OVERLAY_RUSTC_VERSION_MISSING),$(call _ovl_note,rust $(OVERLAY_RUSTC_VERSION) is not available (built with gcc $(_ovl_rust_pool))) ;)
	@$(if $(OVERLAY_RUSTC_GCC_FALLBACK),$(call _ovl_note,none built with the gcc overlay: the one built with the vendor gcc is taken) ;)
endif

overlay-%:
	@$(MAKE) --no-print-directory overlay \
	    ARCH=$(firstword $(subst -, ,$*)) TCVERSION=$(lastword $(subst -, ,$*))

# The two lines an arch build starts with: the toolchain, then each overlay -- green when on,
# grey when off, yellow for a fallback, red when the work dir would stop the build.
_ovl_brief_c   = $(if $(_OVERLAY_$(1)_ANY),$(if $(_ovl_na_$(1)),$(C_DIM)$(2)~N/A$(C_RESET),$(if $(_OVERLAY_$(1)_ON),$(C_GREEN)$(2)~$(OVERLAY_$(1)_VERSION)$(C_RESET),$(C_DIM)$(2)~OFF$(C_RESET))))
_ovl_brief_r   = $(if $(_OVERLAY_RUSTC_ANY),$(if $(_OVERLAY_RUSTC_ON),$(if $(OVERLAY_RUSTC_GCC_FALLBACK),$(C_YELLOW)rustc~$(OVERLAY_RUSTC_VERSION)~(built~with~vendor~gcc~$(_ovl_rust_gcc))$(C_RESET),$(C_GREEN)rustc~$(OVERLAY_RUSTC_VERSION)$(C_RESET)),$(C_DIM)rustc~OFF$(C_RESET)))
_ovl_brief_x   = $(if $(_TC_VARS_OVERLAY_CHANGED),$(C_RED)work~dir~made~with~other~overlays:~make~clean$(C_RESET)) $(if $(OVERLAY_BINUTILS_MISSING)$(OVERLAY_BINUTILS_VERSION_MISSING)$(OVERLAY_GCC_VERSION_MISSING)$(OVERLAY_GCC_NO_BINUTILS)$(OVERLAY_RUSTC_VERSION_MISSING),$(C_YELLOW)!~a~requested~overlay~is~not~shipped$(C_RESET))
_ovl_brief    = $(subst ~, ,$(subst $(space), · ,$(strip $(call _ovl_brief_c,BINUTILS,binutils) $(call _ovl_brief_c,GCC,gcc) $(_ovl_brief_r) $(_ovl_brief_x))))

.PHONY: overlay-brief
overlay-brief:
	@printf "===>  %s%s%s %s   %s\n" "$(C_BOLD)" "$(NAME)" "$(C_RESET)" "$(ARCH)-$(TCVERSION)" "$(_ovl_tc_base)"
ifeq ($(_ovl_any),)
	@printf "===>  %-10s %snone for this arch%s\n" "overlays" "$(C_DIM)" "$(C_RESET)"
else
	@printf "===>  %-10s %s   %sdetails: make overlay-%s%s\n" "overlays" "$(_ovl_brief)" "$(C_DIM)" "$(ARCH)-$(TCVERSION)" "$(C_RESET)"
endif
