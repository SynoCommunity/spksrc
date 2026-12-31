###############################################################################
# spksrc.rules/pre-check.mk
#
# Stops a build that the package, or a package of its tree, refuses for this arch. Read before
# anything is built, in four steps:
#
#   1. ask this package         _refused_reasons, from gates.mk, where the rules are
#   2. ask every dependency     the same question, by a walk of the tree
#   3. no answer                the arch is accepted: the build goes on
#   4. any answer               print them all, then $(error) stops make
#
# Variables:
#  BUILD_UNSUPPORTED_FILE  Set by github build action to collect
#                          and suppress errors for unsupported packages.
#
###############################################################################

include $(BASEDIR)/mk/spksrc.rules/gates.mk

# Not for dependency targets, for the goals that report on a refused arch (_GOALS_REPORT,
# spksrc.common.mk), nor for download-wheels, which only downloads wheel sources, without an arch.
ifeq ($(or $(filter 1,$(DEPENDENCY_WALK)),$(filter $(_GOALS_REPORT) download-wheels,$(MAKECMDGOALS))),)

# -----------------------------------------------------------------------------
# 1. What this package refuses
# -----------------------------------------------------------------------------
# The reasons, comma-joined; empty when it accepts the arch.
_PRECHECK_OWN := $(_refused_reasons)

# -----------------------------------------------------------------------------
# 2. What its tree refuses
# -----------------------------------------------------------------------------
# One word per package that refuses: "<tree>/<package>~<reason>", ~ for the spaces $(shell)
# would split on. The required dependencies only, and this package again, as make check has them.
#
# Once per WORK_DIR: PRECHECK_TREE_DONE, exported in step 3, skips it in the sub-makes, which
# build this same tree, and build-arch-% sets it when its check-brief accepted the tree. Not
# without a version: an ARCH the package forces (noarch) has none yet.
ifneq ($(strip $(TCVERSION)),)
ifneq ($(PRECHECK_TREE_DONE),$(WORK_DIR))
_PRECHECK_TREE := $(shell DEPENDENCY_WALK=1 $(MAKE) -s --no-print-directory dependency-unsupported \
                      ARCH=$(ARCH) TCVERSION=$(TCVERSION) 2>/dev/null \
                      | grep -E '^(cross|driver|spk|diyspk|native|python|kernel)/' | sed 's/ /~/g')
endif
endif

ifeq ($(strip $(_PRECHECK_OWN)$(_PRECHECK_TREE)),)
# -----------------------------------------------------------------------------
# 3. Accepted
# -----------------------------------------------------------------------------
ifneq ($(strip $(TCVERSION)),)
export PRECHECK_TREE_DONE := $(WORK_DIR)
endif

else
# -----------------------------------------------------------------------------
# 4. Refused
# -----------------------------------------------------------------------------
# "Arch 'x64-7.1' is not supported by foo: DSM 7.1 < 7.2 (2 failed check(s) in the tree)"
ifneq ($(ARCH),)
_PRECHECK_MSG := Arch '$(ARCH)$(addprefix -,$(TCVERSION))' is not supported by $(SPK_NAME)$(PKG_NAME)
else
_PRECHECK_MSG := $(NAME) cannot be built
endif
ifneq ($(_PRECHECK_OWN),)
_PRECHECK_MSG := $(_PRECHECK_MSG): $(_PRECHECK_OWN)
endif
ifneq ($(strip $(_PRECHECK_TREE)),)
_PRECHECK_MSG := $(_PRECHECK_MSG) ($(words $(_PRECHECK_TREE)) failed check(s) in the tree)
endif

# On the console, every package that refuses.
$(foreach g,$(_PRECHECK_TREE),$(info ===>  check: $(subst ~, ,$(g))))

# In the package's build log, in make's own words: $(error) stops the parse, before any recipe
# can log. Not under arch-<arch>, which logs make's output already.
ifeq ($(LOGGING_ENABLED),)
$(shell echo "../../mk/spksrc.rules/pre-check.mk: *** $(_PRECHECK_MSG).  Stop." >> $(DEFAULT_LOG))
endif

# In CI's list of unsupported packages, by folder: spk/ffmpeg4 has SPK_NAME = ffmpeg. $$(date),
# for the shell to run it.
SPK_FOLDER = $(notdir $(CURDIR))
ifneq ($(BUILD_UNSUPPORTED_FILE),)
$(shell echo "$$(date +'%Y.%m.%d %H:%M:%S') - $(SPK_FOLDER): $(_PRECHECK_MSG)" >> $(BUILD_UNSUPPORTED_FILE))
endif

$(error $(_PRECHECK_MSG))
endif

endif # not a walk, nor a report
