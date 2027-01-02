###############################################################################
# spksrc.common/macros/version.mk
#
# Version comparisons, through GNU sort -V.
###############################################################################

# Macro: compare two versions
#
#   $(call version_ge,$(TC_GCC),5)   $(call version_lt,$(TC_KERNEL),3.2)
#
# 1 when the relation holds, empty otherwise, for $(if) and ifeq. version_le and version_ge
# hold for equal versions, version_lt and version_gt do not.
#
# The _version_* below compare, a shell each time. These, the ones to call, have memo.mk keep
# the answer: the same comparison again runs no shell.
version_le = $(call memo,_version_le,$(1),$(2))
version_ge = $(call memo,_version_ge,$(1),$(2))
version_lt = $(call memo,_version_lt,$(1),$(2))
version_gt = $(call memo,_version_gt,$(1),$(2))

_version_le = $(shell if printf '%s\n' "$(1)" "$(2)" | sort -VC ; then echo 1; fi)
_version_ge = $(shell if printf '%s\n' "$(1)" "$(2)" | sort -VCr ; then echo 1; fi)
_version_lt = $(shell if [ "$(1)" != "$(2)" ] && printf "%s\n" "$(1)" "$(2)" | sort -VC ; then echo 1; fi)
_version_gt = $(shell if [ "$(1)" != "$(2)" ] && printf "%s\n" "$(1)" "$(2)" | sort -VCr ; then echo 1; fi)
