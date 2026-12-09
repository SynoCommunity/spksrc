###############################################################################
# spksrc.spk/root-task.mk
#
# A root scheduled task for a DSM 7 package: DSM 7 runs no package code as root, but
# an administrator may create a Task Scheduler task that does. With ROOT_SCHEDULED_TASK,
# the install and upgrade wizards create or update that task (the administrator
# confirms with their password), run it at once, and the uninstall wizard deletes it.
#
# Variables:
#  ROOT_SCHEDULED_TASK       the task's script, e.g. src/myapp-boot.sh. Its text IS the
#                            task command: root never runs a file the package can change.
#  ROOT_SCHEDULED_TASK_NAME  the task's name in Task Scheduler (default: SPK_NAME)
#  ROOT_SCHEDULED_TASK_DESC  what the task does, shown in the wizard after "needs a
#                            scheduled task run by root at boot-up: "
#  spk/demoroottask is a working example.
#
# The script runs at every boot and once from the install wizard, before the package
# is installed: it must wait for the package, or do nothing until it is there. One
# that runs on detaches itself (setsid ... &), or Task Scheduler waits for it. DSM
# refuses a "%" in a task command: build one with $(printf '\045').
#
# The script is also shipped as scripts/root_scheduled_task (root-owned on the NAS), for
# the manual setup the wizard describes, which checks its sha256 before running it.
# Ignored below DSM 7, where a package already runs as root.
###############################################################################

ifneq ($(strip $(ROOT_SCHEDULED_TASK)),)
ifeq ($(call version_ge, ${TCVERSION}, 7.0),1)

ROOT_SCHEDULED_TASK_NAME ?= $(SPK_NAME)
ROOT_SCHEDULED_TASK_DESC ?=
ROOT_SCHEDULED_TASK_DIR   = $(MKDIR)/spksrc.spk/root-task
# The manual setup copies the shipped script to /run, checks it and runs it.
ROOT_SCHEDULED_TASK_RUN   = /run/$(ROOT_SCHEDULED_TASK_NAME).root-task

DSM_SCRIPT_FILES += root_scheduled_task
$(DSM_SCRIPTS_DIR)/root_scheduled_task: $(CURDIR)/$(ROOT_SCHEDULED_TASK)
	@if grep -q '%' $<; then \
	   printf '%s\n' "ERROR: $(ROOT_SCHEDULED_TASK) has a \"%\", which DSM refuses in a task command: use \$$(printf '\\045')" ; \
	   exit 1 ; \
	 fi
	$(create_target_dir)
	@$(MSG) "Creating $@"
	@cp $< $@
	@chmod 644 $@

# Merged into the wizards DSM_WIZARDS_DIR holds by then, whether the package ships
# them, generates them or has none: the create step goes last in install_uifile and
# upgrade_uifile (each language too), the delete step in uninstall_uifile, replacing
# the one a previous run added (its functions carry spksrc:root-scheduled-task). A wizard written by a script (*_uifile.sh) cannot take it.
define root_scheduled_task_wizards
@$(MSG) "Add the root scheduled task \"$(ROOT_SCHEDULED_TASK_NAME)\" to the DSM wizards"
@mkdir -p $(DSM_WIZARDS_DIR)
@for f in install_uifile.sh upgrade_uifile.sh uninstall_uifile.sh ; do \
   if [ -f "$(DSM_WIZARDS_DIR)/$$f" ] ; then \
      echo "ERROR: ROOT_SCHEDULED_TASK cannot be added to $$f, a wizard written by a script" ; exit 1 ; \
   fi ; \
done
@sha=$$(sha256sum $(CURDIR)/$(ROOT_SCHEDULED_TASK) | cut -d' ' -f1) ; \
jq -n --rawfile script $(CURDIR)/$(ROOT_SCHEDULED_TASK) \
      --rawfile create_js $(ROOT_SCHEDULED_TASK_DIR)/create.js \
      --rawfile current_js $(ROOT_SCHEDULED_TASK_DIR)/current.js \
      --rawfile delete_js $(ROOT_SCHEDULED_TASK_DIR)/delete.js \
      --arg name "$(ROOT_SCHEDULED_TASK_NAME)" --arg title "Root scheduled task" \
      --arg display "$(DISPLAY_NAME)" --arg desc "$(ROOT_SCHEDULED_TASK_DESC)" \
      --arg manual "cp /var/packages/$(SPK_NAME)/scripts/root_scheduled_task $(ROOT_SCHEDULED_TASK_RUN) && chmod 0700 $(ROOT_SCHEDULED_TASK_RUN) && echo \"$${sha}  $(ROOT_SCHEDULED_TASK_RUN)\" | sha256sum -c --status && /bin/sh $(ROOT_SCHEDULED_TASK_RUN)" \
      -f $(ROOT_SCHEDULED_TASK_DIR)/steps.jq > $(WORK_DIR)/root-task-steps.json
@for kind in install upgrade uninstall ; do \
   step=create ; [ "$$kind" = uninstall ] && step=delete ; \
   [ -f "$(DSM_WIZARDS_DIR)/$${kind}_uifile" ] || echo '[]' > "$(DSM_WIZARDS_DIR)/$${kind}_uifile" ; \
   for f in $(DSM_WIZARDS_DIR)/$${kind}_uifile $(DSM_WIZARDS_DIR)/$${kind}_uifile_??? ; do \
      [ -f "$$f" ] || continue ; \
      jq --slurpfile s $(WORK_DIR)/root-task-steps.json --arg step "$$step" \
         'map(select((.deactivate_v2 // "") | contains("spksrc:root-scheduled-task") | not)) + [ $$s[0][$$step] ]' "$$f" > "$$f.new" \
         && mv -f "$$f.new" "$$f" && chmod 0644 "$$f" || exit 1 ; \
   done ; \
done
endef

endif
endif
