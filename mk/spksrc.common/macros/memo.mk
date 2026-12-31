###############################################################################
# spksrc.common/macros/memo.mk
#
# Remembering a function's result for the rest of a make process.
###############################################################################

# Macro: a function's result, computed once per make process
#
#   version_ge = $(call memo,_version_ge,$(1),$(2))
#   NCPUS      = $(call memo,_nproc)
#
# common.mk is read several times per parse and asks the same questions at each read, each
# answer a forked shell. The first answer is kept in _MEMO_<function>_<a>_<b> and returned
# afterwards. Arguments that cannot be part of a variable name (a blank, =, : or #) are not
# kept: the function then runs at every call.
memo = $(if $(call _memo_ok,$(1),$(2),$(3)),$(call _memo_get,$(1),$(2),$(3)),$(call $(1),$(2),$(3)))

_memo_var = _MEMO_$(1)_$(strip $(2))_$(strip $(3))
_memo_ok  = $(if $(findstring =,$(2)$(3))$(findstring :,$(2)$(3))$(findstring \#,$(2)$(3)),,$(filter 1,$(words $(call _memo_var,$(1),$(2),$(3)))))
_memo_get = $(if $(filter undefined,$(origin $(call _memo_var,$(1),$(2),$(3)))),$(eval $(call _memo_var,$(1),$(2),$(3)) := $$(call $(1),$(2),$(3))))$($(call _memo_var,$(1),$(2),$(3)))
