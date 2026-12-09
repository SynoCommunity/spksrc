# The wizard steps of a root scheduled task, as {create, delete}: spksrc.spk/root-task.mk
# merges create into the install and upgrade wizards, delete into the uninstall one.
# Inputs: $script (the task text), $create_js, $current_js, $delete_js, and $name,
# $title, $display, $desc, $manual (the run command of the manual setup).
def html: gsub("&"; "&amp;") | gsub("<"; "&lt;") | gsub(">"; "&gt;");
def fill($k; $v): gsub("@" + $k + "@"; $v);

{ task_name: $name, owner: {"0": "root"}, event: "bootup", enable: true,
  depend_on_task: "", notify_enable: false, notify_mail: "", notify_if_error: false,
  description: ($display + " root scheduled task"), operation_type: "script",
  operation: $script } as $task
| {
    create: {
      step_title: $title,
      items: [
        { desc: ("DSM 7 does not let a package run anything as root. " + ($display | html)
                 + " needs a scheduled task run by root at boot-up" + (if $desc == "" then "" else ": " + ($desc | html) end)
                 + ". The task holds its own script, so root never runs a file the package can change."
                 + " DSM asks for your password to create a task that runs as root.") },
        { type: "multiselect",
          subitems: [ { key: "root_task_create", desc: ("Create or update the scheduled task \"" + ($name | html) + "\" now (recommended)"),
                        defaultValue: true } ] },
        { type: "password",
          subitems: [ { key: "root_task_password", desc: "Your DSM password", defaultValue: "",
                        validator: { allowBlank: true } } ] },
        { desc: ("<b>Manual setup, only if you untick the box</b><br>Once the package is installed: Control Panel &gt; Task Scheduler &gt; Create &gt; Triggered Task &gt; User-defined script."
                 + " General: task " + ($name | html) + ", user root, event Boot-up. Task Settings &gt; Run command: <code>" + ($manual | html)
                 + "</code><br>Save, select the task, and Run.") }
      ],
      activate_v2: ($current_js | fill("OPERATION"; $script | tojson) | fill("TASK_NAME"; $name | tojson)),
      deactivate_v2: ($create_js | fill("TASK"; $task | tojson) | fill("TITLE"; $title))
    },
    delete: {
      step_title: $title,
      items: [ { desc: ("The scheduled task \"" + ($name | html) + "\", run by root for " + ($display | html) + ", is deleted together with the package.") } ],
      deactivate_v2: ($delete_js | fill("TASK_NAME"; $name | tojson))
    }
  }
