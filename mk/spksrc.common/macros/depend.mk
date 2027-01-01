###############################################################################
# spksrc.common/macros/depend.mk
#
# Dependencies: declaring optional ones, and visiting each once in a walk.
###############################################################################

# Macro: a required dependency
#
#   $(call depend,cross/flac)
#   $(call depend,cross/libaom-latest|cross/libaom-3.8)
#
# Plain DEPENDS, or with | the first alternative that supports the arch -- the last one when
# none does, so the refusal names it. That is what a virtual package is.
depend = $(if $(strip $(2)$(3)),$(error $$(call depend,$(1),...) takes no switches: an optional dependency is $$(call opt_depend,$(1),...)))$(if $(findstring |,$(1)),$(call _depend,$(1),,,1),$(eval DEPENDS += $(1)))

# Macro: an optional dependency, taken where it can be, with the switches that come with it
#
#   $(call opt_depend,cross/intel-mediasdk)
#   $(call opt_depend,cross/vvenc,--enable-libvvenc)
#   $(call opt_depend,cross/x265,--enable-libx265,--disable-libx265)
#   $(call opt_depend,cross/libvmaf-2.3|cross/libvmaf-1.5,--enable-libvmaf)
#
# It is declared in OPTIONAL_DEPENDS, and spksrc.rules/depend.mk adds it to DEPENDS, with $(2)
# in CONFIGURE_ARGS, only where its own tree supports the arch; elsewhere it passes $(3). The
# condition lives in the dependency's floors, not in a copy here. Space-separated packages go
# together (all or none); | lists alternatives, the first supported wins.
opt_depend = $(if $(filter nop,$(2) $(3)),$(error $$(call opt_depend,$(1),...) takes no nop: leave the switches out))$(call _depend,$(1),$(2),$(3))

# What both leave for depend.mk: a placeholder word (_depend_<n>_) in DEPENDS and
# CONFIGURE_ARGS, which it replaces once the verdicts are in. The outcome keeps the place of
# the call, as an ifeq at that line would.
define _depend
$(eval _DEPEND_N := $(words $(_DEPEND_LIST) x))$(eval _DEPEND_LIST += $(_DEPEND_N))\
$(eval _DEPEND_$(_DEPEND_N)_PKGS := $(1))\
$(eval _DEPEND_$(_DEPEND_N)_ON := $(2))\
$(eval _DEPEND_$(_DEPEND_N)_OFF := $(3))\
$(eval _DEPEND_$(_DEPEND_N)_REQ := $(4))\
$(eval OPTIONAL_DEPENDS += $(subst |, ,$(1)))\
$(eval DEPENDS += _depend_$(_DEPEND_N)_)$(eval CONFIGURE_ARGS += _depend_$(_DEPEND_N)_)
endef

# Macro: visit each dependency once per walk
#
#   for depend in $(DEPENDS) ; do $(call dep_seen,$(STAMP_DIR),$$depend) && continue ; ... ; done
#
# Shell test for a recipe walking dependencies through sub-makes. True when $(2) was
# already visited in the walk whose stamps live in directory $(1); otherwise stamps it and
# is false. Each sub-make is a full parse, and a tree shares most of its nodes: without
# it gstreamer's plist walk visited zlib 132 times, for 67 distinct dependencies.
#
# The stamp is the dependency path with / -> __ (cross/zlib -> cross__zlib), created with
# mkdir so that two parallel visitors cannot both claim it. No $(1), or no such directory:
# always false, and every path is walked as before.
dep_seen = { [ -d "$(1)" ] && ! mkdir "$(1)/$$(echo $(2) | sed 's|/|__|g')" 2>/dev/null ; }
