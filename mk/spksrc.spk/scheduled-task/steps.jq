# The wizard steps of a scheduled task, as {create, delete}: spksrc.spk/scheduled-task.mk
# merges create into the install and upgrade wizards, delete into the uninstall one.
# Inputs: $script (the task text), $create_js, $current_js, $delete_js, and $name, $user,
# $event (bootup or shutdown), $title, $display, $desc, $manual (the manual run command).
def html: gsub("&"; "&amp;") | gsub("<"; "&lt;") | gsub(">"; "&gt;");
def fill($k; $v): gsub("@" + $k + "@"; $v);

($user == "root") as $root
| (if $event == "shutdown" then "shutdown" else "boot-up" end) as $when
| (if $event == "shutdown" then "Shutdown" else "Boot-up" end) as $When
| { task_name: $name, owner: {"0": $user}, event: $event, enable: true,
    depend_on_task: "", notify_enable: false, notify_mail: "", notify_if_error: false,
    description: ($display + " scheduled task"), operation_type: "script",
    operation: $script } as $task
| {
    create: {
      step_title: $title,
      items: ([
        { desc: ((if $root then "DSM 7 does not let a package run anything as root. " else "" end)
                 + ($display | html) + " needs a scheduled task run by " + ($user | html) + " at " + $when
                 + (if $desc == "" then "" else ": " + ($desc | html) end) + "."
                 + (if $root then " The task holds its own script, so root never runs a file the package can change."
                                  + " DSM asks for your password to create a task that runs as root." else "" end)) },
        { type: "multiselect",
          subitems: [ { key: "scheduled_task_create", desc: ("Create or update the scheduled task \"" + ($name | html) + "\" now (recommended)"),
                        defaultValue: true } ] }
      ] + (if $root then [
        { type: "password",
          subitems: [ { key: "scheduled_task_password", desc: "Your DSM password", defaultValue: "",
                        validator: { allowBlank: true } } ] }
      ] else [] end) + [
        { desc: ("<b>Manual setup, only if you untick the box</b><br>Once the package is installed: Control Panel &gt; Task Scheduler &gt; Create &gt; Triggered Task &gt; User-defined script."
                 + " General: task " + ($name | html) + ", user " + ($user | html) + ", event " + $When
                 + ". Task Settings &gt; Run command: the command below (click it, select all, copy). Save, select the task, and Run.") },
        # A text field, so the command can be selected and copied; its value is not used.
        { type: "textfield",
          subitems: [ { key: "scheduled_task_command", desc: "Run command", defaultValue: $manual } ] }
      ]),
      activate_v2: ($current_js | fill("OPERATION"; $script | tojson) | fill("TASK_NAME"; $name | tojson)),
      deactivate_v2: ($create_js | fill("TASK"; $task | tojson) | fill("AS_ROOT"; $root | tojson) | fill("TITLE"; $title))
    },
    delete: {
      step_title: $title,
      items: [ { desc: ("The scheduled task \"" + ($name | html) + "\", run by " + ($user | html) + " for " + ($display | html) + ", is deleted together with the package.") } ],
      deactivate_v2: ($delete_js | fill("TASK_NAME"; $name | tojson))
    }
  }
