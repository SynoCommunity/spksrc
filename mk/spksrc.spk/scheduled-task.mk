###############################################################################
# spksrc.spk/scheduled-task.mk
#
# Task Scheduler tasks for a DSM 6 or 7 package, created by its wizards, at boot-up and at
# shutdown, like an init.d script: the install and upgrade wizards create or update them
# and run the boot-up one at once, the uninstall wizard runs the shutdown one and deletes
# them. Mostly run by root, which DSM allows no package code with SERVICE_USER to be:
# the administrator then confirms with their password.
#
# Variables:
#  SCHEDULED_TASK_BOOTUP    the boot-up task: its script, then its arguments, e.g.
#                           src/myapp.sh --start
#  SCHEDULED_TASK_SHUTDOWN  the shutdown task, e.g. src/myapp.sh --stop
#  SCHEDULED_TASK_POSTINSTALL
#                           one-time root task after the package is installed, e.g.
#                           src/myapp.sh --postinstall. It waits for the installed script.
#  SCHEDULED_TASK_USER      who runs them: root (default), or a regular DSM user. Not the
#                           package user: DSM gives no task to a system account (sc-*).
#  SCHEDULED_TASK_NAME      their names' prefix: <name>-bootup, <name>-shutdown
#                           (default: SPK_NAME)
#  SCHEDULED_TASK_DESC      what they do, shown in the wizard; SCHEDULED_TASK_DESC_<LANG>
#                           in another language (SCHEDULED_TASK_DESC_FRE)
#  spk/demoscheduledtask is a working example.
#
# The legacy path embeds each event script's text after a "set -- <arguments>" line.
# Guard-created event tasks instead run the installed root-owned scripts. One that keeps
# running must detach itself (setsid ... &), or Task Scheduler waits for it. DSM refuses
# a "%" in a task command: build one with $(printf '\045'). Script arguments are Make
# words (no spaces or quotes).
#
# The wizard creates one temporary root install guard. After the package is installed,
# the guard creates the boot/shutdown event tasks, runs the optional post-install script,
# runs the boot-up task once, and deletes itself. A canceled install leaves no event task.
# The guard is shell-only and uses synowebapi on DSM 6 and 7.
#
# Each script also ships as scripts/scheduled_task_<event> (root-owned on the NAS), for
# the manual setup the wizard describes, which checks its sha256 before running it.
# From DSM 6 (where a package with SERVICE_USER runs as that user too), ignored below.
###############################################################################

SCHEDULED_TASK_EVENTS = $(if $(strip $(SCHEDULED_TASK_BOOTUP)),bootup) $(if $(strip $(SCHEDULED_TASK_SHUTDOWN)),shutdown)
SCHEDULED_TASK_POSTINSTALL ?=

ifneq ($(strip $(SCHEDULED_TASK_EVENTS))$(strip $(SCHEDULED_TASK_POSTINSTALL)),)
ifeq ($(call version_ge, ${TCVERSION}, 6.0),1)

SCHEDULED_TASK_USER  ?= root
SCHEDULED_TASK_NAME  ?= $(SPK_NAME)
# Root tasks use the install guard on DSM 6 and 7. Regular-user tasks keep the
# wizard-created event tasks; the guard needs root synowebapi access.
SCHEDULED_TASK_USE_GUARD =
ifeq ($(SCHEDULED_TASK_USER),root)
SCHEDULED_TASK_USE_GUARD = 1
endif
ifeq ($(SCHEDULED_TASK_USE_GUARD),)
ifneq ($(strip $(SCHEDULED_TASK_POSTINSTALL)),)
$(error SCHEDULED_TASK_POSTINSTALL requires SCHEDULED_TASK_USER = root)
endif
endif
SCHEDULED_TASK_DESC  ?=
SCHEDULED_TASK_DIR    = $(MKDIR)/spksrc.spk/scheduled-task
# Per event: the script (first word) and its arguments (the others)
scheduled_task_var    = SCHEDULED_TASK_$(if $(filter bootup,$(1)),BOOTUP,SHUTDOWN)
scheduled_task_spec   = $($(call scheduled_task_var,$(1)))
scheduled_task_script = $(firstword $(call scheduled_task_spec,$(1)))
scheduled_task_args   = $(wordlist 2,99,$(call scheduled_task_spec,$(1)))
scheduled_task_postinstall_spec   = $(SCHEDULED_TASK_POSTINSTALL)
scheduled_task_postinstall_script = $(firstword $(SCHEDULED_TASK_POSTINSTALL))
scheduled_task_postinstall_args   = $(wordlist 2,99,$(SCHEDULED_TASK_POSTINSTALL))

# The languages the steps are written in (texts/<lang>.json, DSM's codes): a wizard file
# takes its own (install_uifile_fre), install_uifile and the others English.
SCHEDULED_TASK_LANGS  = $(sort $(basename $(notdir $(wildcard $(SCHEDULED_TASK_DIR)/texts/*.json))))
scheduled_task_desc   = $(or $(SCHEDULED_TASK_DESC_$(shell echo $(1) | tr a-z A-Z)),$(SCHEDULED_TASK_DESC))

ifneq ($(filter sc-%,$(SCHEDULED_TASK_USER)),)
$(error SCHEDULED_TASK_USER '$(SCHEDULED_TASK_USER)' is a system account, which DSM gives no task: use root or a regular DSM user)
endif

# One rule per event, its script as prerequisite: an edited script ships again.
DSM_SCRIPT_FILES += $(addprefix scheduled_task_,$(SCHEDULED_TASK_EVENTS))
define scheduled_task_rule
$(DSM_SCRIPTS_DIR)/scheduled_task_$(1): $(CURDIR)/$(call scheduled_task_script,$(1))
	@if grep -q '%' $$< || echo '$(call scheduled_task_args,$(1))' | grep -q '%' ; then \
	   printf '%s\n' "ERROR: $(call scheduled_task_var,$(1)) has a \"%\", which DSM refuses in a task command: use \$$$$(printf '\\045')" ; \
	   exit 1 ; \
	 fi
	$$(create_target_dir)
	@$$(MSG) "Creating $$@"
	@cp $$< $$@
	@chmod 644 $$@
endef
$(foreach e,$(SCHEDULED_TASK_EVENTS),$(eval $(call scheduled_task_rule,$(e))))

ifneq ($(strip $(SCHEDULED_TASK_POSTINSTALL)),)
DSM_SCRIPT_FILES += scheduled_task_postinstall
$(DSM_SCRIPTS_DIR)/scheduled_task_postinstall: $(CURDIR)/$(scheduled_task_postinstall_script)
	@if grep -q '%' $< || echo '$(scheduled_task_postinstall_args)' | grep -q '%' ; then \
	   printf '%s\n' "ERROR: SCHEDULED_TASK_POSTINSTALL has a percent, which DSM refuses in a task command: use an octal printf" ; \
	   exit 1 ; \
	 fi
	$(create_target_dir)
	@$(MSG) "Creating $@"
	@cp $< $@
	@chmod 644 $@
endif

# Merged into the wizards DSM_WIZARDS_DIR holds by then, whether the package ships
# them, generates them or has none: the create step and the manual setup page go last in
# install_uifile and upgrade_uifile, the delete step in uninstall_uifile, replacing the
# steps a previous run added (their functions carry spksrc:scheduled-task). Each file
# takes the steps in its language, English when there are no texts for it. Only the
# languages the package has: a French file holding nothing but these steps would hide the
# package's own from French users. A package with no wizard of a kind gets every language
# there are texts for. A wizard written by a script (*_uifile.sh) cannot take it.
define scheduled_task_wizards
@$(MSG) "Add the scheduled tasks $(foreach e,$(SCHEDULED_TASK_EVENTS),$(SCHEDULED_TASK_NAME)-$(e)) $(if $(SCHEDULED_TASK_USE_GUARD),and install guard) ($(SCHEDULED_TASK_USER)) to the DSM wizards"
@mkdir -p $(DSM_WIZARDS_DIR)
@for f in install_uifile.sh upgrade_uifile.sh uninstall_uifile.sh ; do \
   if [ -f "$(DSM_WIZARDS_DIR)/$$f" ] ; then \
      echo "ERROR: scheduled tasks cannot be added to $$f, a wizard written by a script" ; exit 1 ; \
   fi ; \
done
@$(foreach e,$(SCHEDULED_TASK_EVENTS),\
   jq -n --arg event $(e) --arg name "$(SCHEDULED_TASK_NAME)-$(e)" \
         --rawfile script $(CURDIR)/$(call scheduled_task_script,$(e)) \
         --arg file /var/packages/$(SPK_NAME)/scripts/scheduled_task_$(e) \
         --arg sha "$$(sha256sum $(CURDIR)/$(call scheduled_task_script,$(e)) | cut -d' ' -f1)" \
         '{ event: $$event, name: $$name, script: $$script, file: $$file, sha: $$sha, args: $$ARGS.positional }' \
         --args $(call scheduled_task_args,$(e)) > $(WORK_DIR)/scheduled-task-$(e).json || exit 1 ;) true
@if [ -n "$(SCHEDULED_TASK_EVENTS)" ]; then cat $(foreach e,$(SCHEDULED_TASK_EVENTS),$(WORK_DIR)/scheduled-task-$(e).json) > $(WORK_DIR)/scheduled-tasks.json; else echo '[]' > $(WORK_DIR)/scheduled-tasks.json; fi
@if [ -n "$(SCHEDULED_TASK_USE_GUARD)" ]; then \
   cp $(SCHEDULED_TASK_DIR)/guard.sh $(DSM_SCRIPTS_DIR)/scheduled_task_guard.sh; \
   { \
      echo "PKG_NAME=$(SPK_NAME)"; \
      echo "PKG_VERSION=$(SPK_VERS)-$(SPK_REV)"; \
      echo "GUARD_TASK=$(SCHEDULED_TASK_NAME)-guard"; \
      echo "TASK_LINES='"; \
      $(foreach e,$(SCHEDULED_TASK_EVENTS),echo '$(e)|$(SCHEDULED_TASK_NAME)-$(e)|/var/packages/$(SPK_NAME)/scripts/scheduled_task_$(e)|$(call scheduled_task_args,$(e))';) \
      echo "'"; \
      if [ -n "$(SCHEDULED_TASK_POSTINSTALL)" ]; then \
         echo "POSTINSTALL_FILE=/var/packages/$(SPK_NAME)/scripts/scheduled_task_postinstall"; \
         echo "POSTINSTALL_ARGS='$(scheduled_task_postinstall_args)'"; \
      else \
         echo "POSTINSTALL_FILE="; \
         echo "POSTINSTALL_ARGS="; \
      fi; \
   } > $(DSM_SCRIPTS_DIR)/scheduled_task_guard.dat; \
   SHA=$$(sha256sum $(DSM_SCRIPTS_DIR)/scheduled_task_guard.dat | cut -d' ' -f1); \
   sed \
      -e 's|@TASK_NAME@|$(SCHEDULED_TASK_NAME)-guard|g' \
      -e 's|@GUARD_SH@|/var/packages/$(SPK_NAME)/scripts/scheduled_task_guard.sh|g' \
      -e 's|@GUARD_DATA@|/var/packages/$(SPK_NAME)/scripts/scheduled_task_guard.dat|g' \
      -e "s|@GUARD_SHA@|$$SHA|g" \
      -e "s|@GUARD_SH_SHA@|$$(sha256sum $(SCHEDULED_TASK_DIR)/guard.sh | cut -d' ' -f1)|g" \
      $(SCHEDULED_TASK_DIR)/guard-command.sh > $(WORK_DIR)/scheduled-task-guard-command.sh ; \
   jq -n --arg event guard --arg name "$(SCHEDULED_TASK_NAME)-guard" \
         --arg file /var/packages/$(SPK_NAME)/scripts/scheduled_task_guard.sh \
         --arg owner "$(SCHEDULED_TASK_USER)" \
         --rawfile script $(WORK_DIR)/scheduled-task-guard-command.sh \
         '{ event: $$event, name: $$name, file: $$file, owner: $$owner, script: $$script, args: [] }' \
         > $(WORK_DIR)/scheduled-task-guard.json || exit 1 ; \
else echo null > $(WORK_DIR)/scheduled-task-guard.json ; fi
@$(foreach l,$(SCHEDULED_TASK_LANGS),\
   jq -n --slurpfile tasks $(WORK_DIR)/scheduled-tasks.json \
         --argjson guard "$$(cat $(WORK_DIR)/scheduled-task-guard.json)" \
         --argjson t "$$(cat $(SCHEDULED_TASK_DIR)/texts/$(l).json)" \
         --rawfile create_js $(SCHEDULED_TASK_DIR)/create.js \
         --rawfile legacy_create_js $(SCHEDULED_TASK_DIR)/create-legacy.js \
         --rawfile current_js $(SCHEDULED_TASK_DIR)/current.js \
         --rawfile manual_js $(SCHEDULED_TASK_DIR)/manual.js \
         --rawfile delete_js $(SCHEDULED_TASK_DIR)/delete.js \
         --arg user "$(SCHEDULED_TASK_USER)" --arg display "$(DISPLAY_NAME)" \
         --arg desc "$(call scheduled_task_desc,$(l))" \
         -f $(SCHEDULED_TASK_DIR)/steps.jq > $(WORK_DIR)/scheduled-task-steps-$(l).json || exit 1 ;) true
@for kind in install upgrade uninstall ; do \
   step=create ; [ "$$kind" = uninstall ] && step=delete ; \
   if [ ! -f "$(DSM_WIZARDS_DIR)/$${kind}_uifile" ] ; then \
      for l in $(SCHEDULED_TASK_LANGS) ; do \
         f="$(DSM_WIZARDS_DIR)/$${kind}_uifile_$$l" ; [ "$$l" = enu ] && f="$(DSM_WIZARDS_DIR)/$${kind}_uifile" ; \
         [ -f "$$f" ] || echo '[]' > "$$f" ; \
      done ; \
   fi ; \
   for f in $(DSM_WIZARDS_DIR)/$${kind}_uifile $(DSM_WIZARDS_DIR)/$${kind}_uifile_??? ; do \
      [ -f "$$f" ] || continue ; \
      l=$${f##*_uifile} ; l=$${l#_} ; [ -n "$$l" ] || l=enu ; \
      steps=$(WORK_DIR)/scheduled-task-steps-$$l.json ; [ -f "$$steps" ] || steps=$(WORK_DIR)/scheduled-task-steps-enu.json ; \
      jq --slurpfile s "$$steps" --arg step "$$step" \
         'map(select(((.activate_v2 // "") + (.deactivate_v2 // "")) | contains("spksrc:scheduled-task") | not)) + $$s[0][$$step]' "$$f" > "$$f.new" \
         && mv -f "$$f.new" "$$f" && chmod 0644 "$$f" || exit 1 ; \
   done ; \
done
endef

endif
endif
