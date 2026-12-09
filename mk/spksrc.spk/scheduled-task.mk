###############################################################################
# spksrc.spk/scheduled-task.mk
#
# A Task Scheduler task for a DSM 7 package, created by its wizards: the install and
# upgrade wizards create or update the task and run it at once, the uninstall wizard
# deletes it. Mostly run by root, which DSM 7 allows no package code to be: the
# administrator then confirms with their password.
#
# Variables:
#  SCHEDULED_TASK        the task's script, e.g. src/myapp-task.sh. Its text IS the task
#                        command: no file the package can change is run.
#  SCHEDULED_TASK_USER   who runs it: root (default), or a regular DSM user. Not the package
#                        user: DSM gives no task to a system account (sc-*).
#  SCHEDULED_TASK_EVENT  bootup (default) or shutdown
#  SCHEDULED_TASK_NAME   its name in Task Scheduler (default: SPK_NAME)
#  SCHEDULED_TASK_DESC   what it does, shown in the wizard
#  spk/demoscheduledtask is a working example.
#
# The script runs at every boot (or shutdown) and once from the install wizard, before
# the package is installed: it must wait for the package, or do nothing until it is
# there. One that runs on detaches itself (setsid ... &), or Task Scheduler waits for it.
# DSM refuses a "%" in a task command: build one with $(printf '\045').
#
# The script also ships as scripts/scheduled_task (root-owned on the NAS), for the
# manual setup the wizard describes, which checks its sha256 before running it.
# Ignored below DSM 7.
###############################################################################

ifneq ($(strip $(SCHEDULED_TASK)),)
ifeq ($(call version_ge, ${TCVERSION}, 7.0),1)

SCHEDULED_TASK_USER  ?= root
SCHEDULED_TASK_EVENT ?= bootup
SCHEDULED_TASK_NAME  ?= $(SPK_NAME)
SCHEDULED_TASK_DESC  ?=
SCHEDULED_TASK_DIR    = $(MKDIR)/spksrc.spk/scheduled-task
SCHEDULED_TASK_FILE   = /var/packages/$(SPK_NAME)/scripts/scheduled_task

ifneq ($(filter sc-%,$(SCHEDULED_TASK_USER)),)
$(error SCHEDULED_TASK_USER '$(SCHEDULED_TASK_USER)' is a system account, which DSM gives no task: use root or a regular DSM user)
endif
ifeq ($(filter bootup shutdown,$(SCHEDULED_TASK_EVENT)),)
$(error SCHEDULED_TASK_EVENT is bootup or shutdown, not '$(SCHEDULED_TASK_EVENT)')
endif

DSM_SCRIPT_FILES += scheduled_task
$(DSM_SCRIPTS_DIR)/scheduled_task: $(CURDIR)/$(SCHEDULED_TASK)
	@if grep -q '%' $<; then \
	   printf '%s\n' "ERROR: $(SCHEDULED_TASK) has a \"%\", which DSM refuses in a task command: use \$$(printf '\\045')" ; \
	   exit 1 ; \
	 fi
	$(create_target_dir)
	@$(MSG) "Creating $@"
	@cp $< $@
	@chmod 644 $@

# Merged into the wizards DSM_WIZARDS_DIR holds by then, whether the package ships
# them, generates them or has none: the create step goes last in install_uifile and
# upgrade_uifile (each language too), the delete step in uninstall_uifile, replacing the
# one a previous run added (its functions carry spksrc:scheduled-task). A wizard
# written by a script (*_uifile.sh) cannot take it.
define scheduled_task_wizards
@$(MSG) "Add the scheduled task \"$(SCHEDULED_TASK_NAME)\" ($(SCHEDULED_TASK_USER), $(SCHEDULED_TASK_EVENT)) to the DSM wizards"
@mkdir -p $(DSM_WIZARDS_DIR)
@for f in install_uifile.sh upgrade_uifile.sh uninstall_uifile.sh ; do \
   if [ -f "$(DSM_WIZARDS_DIR)/$$f" ] ; then \
      echo "ERROR: SCHEDULED_TASK cannot be added to $$f, a wizard written by a script" ; exit 1 ; \
   fi ; \
done
@sha=$$(sha256sum $(CURDIR)/$(SCHEDULED_TASK) | cut -d' ' -f1) ; \
jq -n --rawfile script $(CURDIR)/$(SCHEDULED_TASK) \
      --rawfile create_js $(SCHEDULED_TASK_DIR)/create.js \
      --rawfile current_js $(SCHEDULED_TASK_DIR)/current.js \
      --rawfile delete_js $(SCHEDULED_TASK_DIR)/delete.js \
      --arg name "$(SCHEDULED_TASK_NAME)" --arg user "$(SCHEDULED_TASK_USER)" \
      --arg event "$(SCHEDULED_TASK_EVENT)" --arg title "Scheduled task" \
      --arg display "$(DISPLAY_NAME)" --arg desc "$(SCHEDULED_TASK_DESC)" \
      --arg manual "echo \"$${sha}  $(SCHEDULED_TASK_FILE)\" | sha256sum -c --status && /bin/sh $(SCHEDULED_TASK_FILE)" \
      -f $(SCHEDULED_TASK_DIR)/steps.jq > $(WORK_DIR)/scheduled-task-steps.json
@for kind in install upgrade uninstall ; do \
   step=create ; [ "$$kind" = uninstall ] && step=delete ; \
   [ -f "$(DSM_WIZARDS_DIR)/$${kind}_uifile" ] || echo '[]' > "$(DSM_WIZARDS_DIR)/$${kind}_uifile" ; \
   for f in $(DSM_WIZARDS_DIR)/$${kind}_uifile $(DSM_WIZARDS_DIR)/$${kind}_uifile_??? ; do \
      [ -f "$$f" ] || continue ; \
      jq --slurpfile s $(WORK_DIR)/scheduled-task-steps.json --arg step "$$step" \
         'map(select((.deactivate_v2 // "") | contains("spksrc:scheduled-task") | not)) + [ $$s[0][$$step] ]' "$$f" > "$$f.new" \
         && mv -f "$$f.new" "$$f" && chmod 0644 "$$f" || exit 1 ; \
   done ; \
done
endef

endif
endif
