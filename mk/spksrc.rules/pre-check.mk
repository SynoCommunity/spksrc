###############################################################################
# spksrc.rules/pre-check.mk
#
# Stops a build the package or its tree refuses for this arch. The rules are in gates.mk, which
# make check reads too.
#
# Variables:
#  BUILD_UNSUPPORTED_FILE  Set by github build action to collect
#                          and suppress errors for unsupported packages.
#
###############################################################################

# Disabled for dependency targets, for the goals that report on a refused arch (_GOALS_REPORT,
# spksrc.common.mk), and for download-wheels, which only downloads wheel sources, without an arch.
ifeq ($(or $(filter 1,$(DEPENDENCY_WALK)),$(filter $(_GOALS_REPORT) download-wheels,$(MAKECMDGOALS))),)

include $(BASEDIR)/mk/spksrc.rules/gates.mk

# SPK_FOLDER    
# name of the spk package folder
# github status check does not rely on the (SPK) NAME but uses the folder name
# required for packages that have folder name different to SPK_NAME (sonarr -> nzbget, mono-58 -> mono)
SPK_FOLDER = $(notdir $(CURDIR))

# Report a fatal pre-check, then stop. Three destinations, because each has a different
# reader: the console, this package's own build log, and -- when CI sets it -- the
# collected list of unsupported packages.
#
# The build log needs saying explicitly. $(error) fires at PARSE time, so no recipe ever
# runs, and RUNLOG does its teeing from inside one: the log was left holding the
# single "BUILDING package" line that build-arch-% writes before descending (#7393).
#
# The timestamp is $$(date), escaped, so the SHELL expands it. Written as $(date ...) it
# was make expanding an undefined variable, and every collected line began with " - ".
# Only when nobody above is teeing: through arch-% the real make error, line number and
# all, already reaches the log. Synthesised in make's own shape rather than the "===>"
# house style so the two are not confused -- minus the ":<line>", which make does not
# expose to a makefile.
define precheck_fatal
$(if $(LOGGING_ENABLED),,$(shell echo "$(lastword $(MAKEFILE_LIST)): *** $(1).  Stop." >> $(DEFAULT_LOG)))
$(if $(BUILD_UNSUPPORTED_FILE),$(shell echo "$$(date +'%Y.%m.%d %H:%M:%S') - $(SPK_FOLDER): $(1)" >> $(BUILD_UNSUPPORTED_FILE)))
$(error $(1))
endef

# Every gate in the tree, required ones only, as `make check-<arch>-<vers>` walks it: a
# package is as blocked by a floor it never declared. ~ carries the spaces $(shell) eats.
# Walked once per WORK_DIR: PRECHECK_TREE_DONE (exported once the tree passed) skips it for
# every later parse into that WORK_DIR, all inside the tree already checked. Only once the
# version is known: an ARCH the package forces (noarch) would be walked with none.
ifneq ($(strip $(TCVERSION)),)
ifneq ($(PRECHECK_TREE_DONE),$(WORK_DIR))
_TREE_GATES := $(shell DEPENDENCY_WALK=1 $(MAKE) -s --no-print-directory dependency-unsupported \
                   ARCH=$(ARCH) TCVERSION=$(TCVERSION) 2>/dev/null \
                   | grep -E '^(cross|driver|spk|diyspk|native|python|kernel)/' | sed 's/ /~/g')
endif
endif

# What this package refuses on its own, then how much the tree adds.
_OWN_GATES := $(_why_unsupported)
_own_why    = $(if $(ARCH),Arch '$(ARCH)$(addprefix -,$(TCVERSION))' is not supported by $(SPK_NAME)$(PKG_NAME),$(NAME) cannot be built)$(if $(_OWN_GATES),: $(_OWN_GATES))
_tree_why   = $(if $(strip $(_TREE_GATES)), ($(words $(_TREE_GATES)) failed check(s) in the tree))

# Refuse the arch, naming every gate rather than the first, so one run tells the whole story.
ifneq ($(strip $(_OWN_GATES)$(_TREE_GATES)),)
  $(foreach _g,$(_TREE_GATES),$(info ===>  check: $(subst ~, ,$(_g))))
  $(call precheck_fatal,$(_own_why)$(_tree_why))
endif
ifneq ($(strip $(TCVERSION)),)
export PRECHECK_TREE_DONE := $(WORK_DIR)
endif

endif # ifeq (DEPENDENCY_WALK / check goal)
