# The wizard steps of a package's scheduled tasks, in one language, as {create, delete},
# each a list: scheduled-task.mk appends create (the step that creates the tasks, then the
# manual setup page) to the install and upgrade wizards, delete to the uninstall one.
# Inputs: $tasks (one {event, name, script, file, sha, args} per task), $guard
# (null or the one-time install guard {event, name, file, owner, script, args}), $t
# (the texts of the language, texts/<lang>.json), $create_js, $current_js, $manual_js,
# $delete_js, $user, $display, $desc.
def html: gsub("&"; "&amp;") | gsub("<"; "&lt;") | gsub(">"; "&gt;");
def fill($k; $v): gsub("@" + $k + "@"; $v);
# A text with its {key} parts replaced: fmt({display: ..., user: ...})
def fmt($o): reduce ($o | to_entries[]) as $e (.; gsub("\\{" + $e.key + "\\}"; $e.value));
def squote: "'" + gsub("'"; "'\\''") + "'";
def When: if .event == "shutdown" then $t.event_shutdown else $t.event_bootup end;
# The arguments reach the script as "set -- <arguments>" ahead of its text.
def setline: if (.args | length) == 0 then "" else "set -- " + (.args | map(squote) | join(" ")) + "\n" end;
def manual: "echo \"" + .sha + "  " + .file + "\" | sha256sum -c --status && /bin/sh " + .file
            + (if (.args | length) == 0 then "" else " " + (.args | map(squote) | join(" ")) end);

($user == "root") as $root
| (if $guard then $create_js else $legacy_create_js end) as $create
| [ $tasks[] | { name, event, operation: (setline + .script) } ] as $defs
| [ $defs[] | { task_name: .name, owner: {"0": $user}, event: .event, enable: true,
                depend_on_task: "", notify_enable: false, notify_mail: "", notify_if_error: false,
                description: ($display + " scheduled task"), operation_type: "script",
                operation: .operation } ] as $taskobjs
| ([ $tasks[] as $k | (if $k.event == "shutdown" then $t.at_shutdown else $t.at_bootup end)
                | fmt({name: ("\"" + ($k.name | html) + "\"")}) ]
   | join($t.and)) as $list
| { display: ($display | html), user: ($user | html), list: $list } as $words
| {
    create: [{
      step_title: $t.title,
      items: ([
        { desc: (($t.needs | fmt($words))
                 + (if $desc == "" then "" else " " + ($desc | html) + "." end)
                 + (if $guard then " " + $t.guard_note else "" end)
                 + (if $root then " " + $t.root_note else "" end)
                 + " " + $t.untick) },
        { type: "multiselect",
          subitems: [ { key: "scheduled_task_create", desc: $t.checkbox, defaultValue: true } ] }
      ] + (if $root then [
        { type: "password",
          subitems: [ { key: "scheduled_task_password", desc: $t.password, defaultValue: "",
                        validator: { allowBlank: true } } ] }
      ] else [] end)),
      activate_v2: $current_js,
      deactivate_v2: ($create | fill("TASKS"; $taskobjs | tojson) | fill("AS_ROOT"; $root | tojson)
                      | fill("MANUAL_TITLE"; $t.manual_title) | fill("TEXTS"; $t.js | tojson)
                      | fill("TITLE"; $t.title) | fill("GUARD"; ($guard // null | tojson)))
    }, {
      # Shown when the tasks were not created: the step before routes Next past it otherwise.
      # Its title is how that step finds it (MANUAL_TITLE), in the same language.
      step_title: $t.manual_title,
      items: ([ { desc: (($t.manual | fmt($words))
                         + (if any($tasks[]; .event == "bootup") then $t.manual_run else $t.manual_save end)) } ] + [ $tasks[] |
        # Text fields, so the commands can be selected and copied; their values are not used.
        { type: "textfield",
          subitems: [ { key: ("scheduled_task_command_" + .event),
                        desc: ((.name | html) + " (" + When + ")"), defaultValue: manual } ] }
      ]),
      activate_v2: $manual_js
    }],
    delete: [{
      step_title: $t.title,
      items: [ { desc: ((if any($tasks[]; .event == "shutdown") then $t.uninstall_stop else $t.uninstall end) | fmt($words)) } ],
      deactivate_v2: ($delete_js | fill("TASKS"; $defs | tojson)
                      | fill("GUARD"; ($guard // null | tojson)))
    }]
  }
