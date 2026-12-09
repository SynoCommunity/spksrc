# The wizard steps of a package's scheduled tasks, as {create, delete}, each a list:
# scheduled-task.mk appends create (the step that creates the tasks, then the manual setup
# page) to the install and upgrade wizards, delete to the uninstall one.
# Inputs: $tasks (one {event, name, script, file, sha, args} per task), $create_js,
# $current_js, $manual_js, $delete_js, $user, $title, $display, $desc.
def html: gsub("&"; "&amp;") | gsub("<"; "&lt;") | gsub(">"; "&gt;");
def fill($k; $v): gsub("@" + $k + "@"; $v);
def squote: "'" + gsub("'"; "'\\''") + "'";
def when: if .event == "shutdown" then "shutdown" else "boot-up" end;
def When: if .event == "shutdown" then "Shutdown" else "Boot-up" end;
# The arguments reach the script as "set -- <arguments>" ahead of its text.
def setline: if (.args | length) == 0 then "" else "set -- " + (.args | map(squote) | join(" ")) + "\n" end;
def manual: "echo \"" + .sha + "  " + .file + "\" | sha256sum -c --status && /bin/sh " + .file
            + (if (.args | length) == 0 then "" else " " + (.args | map(squote) | join(" ")) end);

($user == "root") as $root
| [ $tasks[] | { name, event, operation: (setline + .script) } ] as $defs
| [ $defs[] | { task_name: .name, owner: {"0": $user}, event: .event, enable: true,
                depend_on_task: "", notify_enable: false, notify_mail: "", notify_if_error: false,
                description: ($display + " scheduled task"), operation_type: "script",
                operation: .operation } ] as $taskobjs
| ([ $tasks[] | "\"" + (.name | html) + "\" at " + when ] | join(" and ")) as $list
| {
    create: [{
      step_title: $title,
      items: ([
        { desc: ((if $root then "DSM 7 does not let a package run anything as root. " else "" end)
                 + ($display | html) + " needs scheduled tasks run by " + ($user | html) + ": " + $list
                 + (if $desc == "" then "" else ". " + ($desc | html) end) + "."
                 + (if $root then " Each task holds its own script, so root never runs a file the package can change."
                                  + " DSM asks for your password to create tasks that run as root." else "" end)
                 + " Untick the box to set them up by hand: the next page shows how.") },
        { type: "multiselect",
          subitems: [ { key: "scheduled_task_create", desc: "Create or update the scheduled tasks now (recommended)",
                        defaultValue: true } ] }
      ] + (if $root then [
        { type: "password",
          subitems: [ { key: "scheduled_task_password", desc: "Your DSM password", defaultValue: "",
                        validator: { allowBlank: true } } ] }
      ] else [] end)),
      activate_v2: ($current_js | fill("TASKS"; $defs | tojson)),
      deactivate_v2: ($create_js | fill("TASKS"; $taskobjs | tojson) | fill("AS_ROOT"; $root | tojson) | fill("MANUAL_TITLE"; $title + ": manual setup") | fill("TITLE"; $title))
    }, {
      # Shown when the tasks were not created: the step before routes Next past it otherwise.
      step_title: ($title + ": manual setup"),
      items: ([
        { desc: ("Once the package is installed, for each task below: Control Panel &gt; Task Scheduler &gt; Create &gt; Triggered Task &gt; User-defined script."
                 + " General: the task's name, user " + ($user | html) + ", its event. Task Settings &gt; Run command: its command (click it, select all, copy)."
                 + " Save, then Run the boot-up task.") }
      ] + [ $tasks[] |
        # Text fields, so the commands can be selected and copied; their values are not used.
        { type: "textfield",
          subitems: [ { key: ("scheduled_task_command_" + .event),
                        desc: ((.name | html) + " (" + When + ")"), defaultValue: manual } ] }
      ]),
      activate_v2: $manual_js
    }],
    delete: [{
      step_title: $title,
      items: [ { desc: ("The scheduled tasks " + $list + ", run by " + ($user | html) + " for " + ($display | html)
                        + ", are deleted together with the package"
                        + (if any($tasks[]; .event == "shutdown") then ", after the shutdown task has run" else "" end) + ".") } ],
      deactivate_v2: ($delete_js | fill("TASKS"; $defs | tojson))
    }]
  }
