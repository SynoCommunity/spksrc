# Installation Wizards

Wizards provide an optional user interface during package installation to collect configuration settings. All wizard files are optional and only needed if input is required from the user.

## Overview

spksrc uses Mustache templates for wizard definitions:

- **install_uifile** - Shown during installation
- **upgrade_uifile** - Shown during upgrade (optional)
- **uninstall_uifile** - Shown during uninstall (optional)

## Naming Conventions

There are two types of variables in wizard templates:

1. **Mustache substitutions** - Use `UPPERCASE_WITH_UNDERSCORES` for text that gets replaced during build. These are defined in the `.yml` files and substituted into the template.

2. **Input keys** - Use lowercase `wizard_` prefix for values that get passed to `service-setup.sh`. These are the actual form field keys that DSM collects from the user.

Example:
```json
{
    "step_title": "{{{CONFIGURATION_STEP_TITLE}}}",   // Mustache - replaced at build
    "subitems": [{
        "key": "wizard_data_share",                   // Input key - passed to scripts
        "desc": "{{{SHARE_NAME_LABEL}}}"             // Mustache - replaced at build
    }]
}
```

## File Structure

```
spk/<package>/src/wizard_templates/
├── install_uifile           # Mustache template (JSON)
├── install_uifile.yml       # String substitutions
├── install_uifile_fre.yml   # French translations
├── install_uifile_ger.yml   # German translations
└── ...                      # Other languages
```

## Basic Template

### install_uifile

```json
[{
    "step_title": "{{{CONFIGURATION_TITLE}}}",
    "items": [{
        "type": "textfield",
        "desc": "{{{SHARE_NAME_DESC}}}",
        "subitems": [{
            "key": "wizard_data_share",
            "desc": "{{{SHARE_NAME_LABEL}}}",
            "defaultValue": "mypackage",
            "validator": {
                "allowBlank": false,
                "regex": {
                    "expr": "/^[a-zA-Z][a-zA-Z0-9_-]*$/",
                    "errorText": "{{{SHARE_NAME_INVALID}}}"
                }
            }
        }]
    }]
}]
```

### install_uifile.yml

```yaml
CONFIGURATION_TITLE: "Configuration"
SHARE_NAME_DESC: "Enter the name of the shared folder to use."
SHARE_NAME_LABEL: "Shared folder name"
SHARE_NAME_INVALID: "Invalid folder name. Use only letters, numbers, hyphens, and underscores."
```

## Input Types

### Text Field

```json
{
    "type": "textfield",
    "desc": "Enter a value",
    "subitems": [{
        "key": "wizard_variable_name",
        "desc": "Label",
        "defaultValue": "default"
    }]
}
```

### Password Field

```json
{
    "type": "password",
    "desc": "Enter password",
    "subitems": [{
        "key": "wizard_password",
        "desc": "Password"
    }]
}
```

### Checkbox

```json
{
    "type": "singleselect",
    "desc": "Enable feature?",
    "subitems": [{
        "key": "wizard_enable_feature",
        "desc": "Enable feature",
        "defaultValue": true
    }]
}
```

### Dropdown

```json
{
    "type": "combobox",
    "desc": "Select option",
    "subitems": [{
        "key": "wizard_selection",
        "desc": "Option",
        "defaultValue": "option1",
        "editable": false,
        "mode": "local",
        "displayField": "display",
        "valueField": "value",
        "store": {
            "xtype": "arraystore",
            "fields": ["display", "value"],
            "data": [
                ["Option 1", "option1"],
                ["Option 2", "option2"]
            ]
        }
    }]
}
```

## Validation

### Required Field

```json
"validator": {
    "allowBlank": false
}
```

### Regex Validation

```json
"validator": {
    "allowBlank": false,
    "regex": {
        "expr": "/^[a-z0-9_]+$/",
        "errorText": "Invalid format"
    }
}
```

### Minimum Length

```json
"validator": {
    "minLength": 8
}
```

## Multi-Step Wizards

```json
[
    {
        "step_title": "Step 1: Basic Settings",
        "items": [...]
    },
    {
        "step_title": "Step 2: Advanced Settings",
        "items": [...]
    }
]
```

## Accessing Wizard Values

Wizard values are available in service scripts:

```bash
# In service-setup.sh
service_postinst() {
    echo "User selected: ${wizard_data_share}"
}
```

### Shared Folder Integration

For shared folder selection, use `SERVICE_WIZARD_SHARENAME` in Makefile:

```makefile
SERVICE_WIZARD_SHARENAME = wizard_data_share
```

This provides `${SHARE_PATH}` in service scripts with the full path to the selected share.

## Localization

### Language Files

Create `<name>_<lang>.yml` for each language:

| Suffix | Language |
|--------|----------|
| `_chs` | Chinese (Simplified) |
| `_cht` | Chinese (Traditional) |
| `_csy` | Czech |
| `_dan` | Danish |
| `_fre` | French |
| `_ger` | German |
| `_hun` | Hungarian |
| `_ita` | Italian |
| `_jpn` | Japanese |
| `_krn` | Korean |
| `_nld` | Dutch |
| `_nor` | Norwegian |
| `_plk` | Polish |
| `_ptb` | Portuguese (Brazil) |
| `_ptg` | Portuguese |
| `_rus` | Russian |
| `_spn` | Spanish |
| `_sve` | Swedish |
| `_trk` | Turkish |

### Example Translation

**install_uifile_fre.yml:**

```yaml
CONFIGURATION_TITLE: "Configuration"
SHARE_NAME_DESC: "Entrez le nom du dossier partagé à utiliser."
SHARE_NAME_LABEL: "Nom du dossier partagé"
SHARE_NAME_INVALID: "Nom de dossier invalide."
```

## Best Practices

1. **Keep it simple** - Only ask for essential information
2. **Provide defaults** - Use sensible `defaultValue`
3. **Validate input** - Prevent invalid configurations
4. **Add notes** - Explain that shares should be created beforehand for specific volumes
5. **Translate** - Provide at least English strings
6. **Test thoroughly** - Test on actual DSM installations

## Scheduled Tasks (DSM 6 and 7)

A package's wizards can create **Task Scheduler tasks** run at boot-up and at shutdown,
like an init.d script. It is mostly for what DSM refuses to package code that runs as
its own user (`SERVICE_USER`, always on DSM 7): running as **root** (load a kernel module, grant a capability, start a daemon that must be root):

```makefile
SCHEDULED_TASK_BOOTUP   = src/mypackage.sh --start
SCHEDULED_TASK_SHUTDOWN = src/mypackage.sh --stop
SCHEDULED_TASK_DESC     = It loads the tun module and starts the daemon, then stops it
```

| Variable | Description |
|----------|-------------|
| `SCHEDULED_TASK_BOOTUP` | The boot-up task: its script, then its arguments |
| `SCHEDULED_TASK_SHUTDOWN` | The shutdown task: its script, then its arguments |
| `SCHEDULED_TASK_POSTINSTALL` | Root tasks on DSM 6/7: post-install hook run by the install guard: its script, then its arguments |
| `SCHEDULED_TASK_USER` | Who runs them: `root` (default), or a regular DSM user. Not the package user: DSM gives no task to a system account such as `sc-<package>`, and the build stops on one |
| `SCHEDULED_TASK_NAME` | Their names' prefix: `<name>-bootup`, `<name>-shutdown` (default: the package name) |
| `SCHEDULED_TASK_DESC` | What they do, shown in the wizard; `SCHEDULED_TASK_DESC_<LANG>` in another language |

Either task may be set alone. On the legacy path the task command is its script's text,
after a `set -- <arguments>` line; the guard path instead creates event tasks that run the
installed root-owned scripts. In both cases root never runs a file the package user can
change: on DSM 6, 7.1 and 7.4, `/var/packages/<package>` and its `scripts/` folder and files
belong to root (755), only `target` belongs to the package user. The guard task checks the
hashes of both its script and its data file before running them. The install guard is generated as `scripts/scheduled_task_guard.sh` plus a
package-specific data file; the guard task runs the installed script, and the package's
`scripts/scheduled_task_postinstall` is the optional post-install hook it runs before
deleting itself. The install guard is used on DSM 6 and 7 with
`SCHEDULED_TASK_USER = root`. Regular-user builds keep the wizard-created event tasks
directly; the guard is not used, and combining `SCHEDULED_TASK_POSTINSTALL` with a
non-root user is a build error. The guard waits at most ten minutes for the package, then
gives up with a DSM notification, as it does when a task cannot be created or the
post-install script fails. It cannot distinguish a same-version reinstall; use a
version/revision change for upgrades.

- **Install and upgrade:** a step, last in the wizard, creates one temporary root
  **install guard** as a boot-up event task and runs it immediately. Once the package is
  installed, the guard creates or updates the boot-up and shutdown tasks as root, runs
  the optional post-install script, runs the boot-up task once, and deletes itself. If
  the wizard is canceled or the installation fails, the guard times out and deletes
  itself without creating permanent boot/shutdown tasks. A wrong password keeps the step,
  to type it again.
- **Run by root:** the administrator types their DSM password once, as DSM asks for any
  task that runs as root. DSM 7.2 creates the tasks through `SYNO.Core.EventScheduler.Root`
  with a password token (asked for each task, as one may serve once), DSM 6, 7.0 and 7.1
  through `SYNO.Core.EventScheduler`; the wizard finds out which at run time, so one
  package works on both. The password field is emptied before the wizard goes on, so it
  never reaches the package scripts.
- **Run by a regular user:** no password, the installing administrator's session creates
  them. A package cannot know the users of a NAS, so this is for a build of your own; only
  root has been tested on a NAS so far.
- **Uninstall:** a step runs the shutdown task, if any, then deletes the tasks. The
  install guard normally deleted itself; the uninstall step removes a leftover one too.
- **Manual setup:** when the box is unticked or DSM refuses the tasks, the next page explains
  how to create them by hand, each command in a text field that can be copied; it is skipped
  once they are created. Each script ships as `scripts/scheduled_task_<event>`, owned by root
  on the NAS, and the command checks its sha256 before running it. The optional
  `SCHEDULED_TASK_POSTINSTALL` hook is only run by the install guard: when the guard is not
  used, run its installed script manually as root after installation.

Write the script with these rules in mind:

- The legacy boot-up task runs once from the install wizard, **before** the package is
  installed, then at every boot; guard-created tasks run after installation. Write the
  script to wait for `/var/packages/<package>/INFO` when used on the legacy path.
- A task that keeps running must detach itself, or Task Scheduler waits for it. The install
  guard also runs the boot-up script itself, once, and waits for it before deleting itself.
- Run by root, never run a file under `target/` or `var/` (the package user owns them), and
  never write into a directory the package user controls: a symlink there would send the
  write anywhere. Do such work as the package user (`su -s /bin/sh sc-<package> -c ...`).
- DSM refuses a `%` in a task command, and the build stops on one: write `$(printf '\045')`.
- The command starts with the `set -- <arguments>` line, so the script's shebang is not its
  first line: write it for `/bin/sh`, not Bash.
- The arguments are Make words: no spaces or quotes inside one.
- At uninstall the wizard starts the shutdown task, then deletes the tasks; it does not
  wait for the script to end, and the package's files go right after: keep what the
  shutdown script needs in its own text.
- Task Scheduler knows the boot-up and shutdown of the NAS, not the start and stop of a
  package: a root task that must follow the package keeps running and watches it
  (`synopkg status <package>`).

The step is added to the wizards the package ships, generates or does not have. Each wizard
file takes it in its own language (`install_uifile_fre` in French), from the texts in
`mk/spksrc.spk/scheduled-task/texts/<lang>.json`, English when there are none for it;
`SCHEDULED_TASK_DESC_<LANG>` gives the package's description in that language
(`SCHEDULED_TASK_DESC_FRE`). Only the languages the package already has are written, so a
French file never holds the tasks' steps without the package's own; a package with no
wizard of a kind gets every language there are texts for. A wizard written by a script
(`install_uifile.sh`) cannot take it. The tasks are ignored below DSM 6. They have been tested on
DSM 6, 7.1 and 7.4, on both sides of the change DSM 7.2 brought (`EventScheduler.Root`).

`spk/demoscheduledtask` is a working example: one script, run by root with `start` at
boot-up and `stop` at shutdown, appends a line saying what ran and as whom to
`/var/log/packages/demoscheduledtask.log` and shows a DSM notification. The log is outside the
package, so the `stop` line of the uninstall wizard's shutdown task outlives the package's
files, which go at once on DSM 6.

## Example: Share Name Wizard

A common pattern for packages needing a shared folder:

**install_uifile:**

```json
[{
    "step_title": "{{{DATA_STORAGE_TITLE}}}",
    "items": [{
        "desc": "{{{SHARE_NOTE}}}"
    }, {
        "type": "textfield",
        "desc": "{{{SHARE_DESC}}}",
        "subitems": [{
            "key": "wizard_data_share",
            "desc": "{{{SHARE_LABEL}}}",
            "defaultValue": "mypackage",
            "validator": {
                "allowBlank": false,
                "regex": {
                    "expr": "/^[a-zA-Z][a-zA-Z0-9_-]*$/",
                    "errorText": "{{{SHARE_INVALID}}}"
                }
            }
        }]
    }]
}]
```

**install_uifile.yml:**

```yaml
DATA_STORAGE_TITLE: "Data Storage"
SHARE_NOTE: "Note: If you want to use a specific volume, create the shared folder before installing this package."
SHARE_DESC: "Enter the name of the shared folder where data will be stored."
SHARE_LABEL: "Shared folder"
SHARE_INVALID: "Invalid folder name. Use letters, numbers, hyphens, and underscores only."
```
