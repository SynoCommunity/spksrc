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

## Root Scheduled Task (DSM 7)

DSM 7 runs no package code as root. A package that needs root for one thing (load a
kernel module, grant a capability, start a daemon that must be root) can ask the
administrator for a **scheduled task run by root**, which Task Scheduler runs at every boot.
With `ROOT_SCHEDULED_TASK`, the framework adds the wizard steps that manage it:

```makefile
ROOT_SCHEDULED_TASK = src/mypackage-boot.sh
ROOT_SCHEDULED_TASK_DESC = it loads the tun module and grants the network capability
```

- **Install and upgrade:** a step, last in the wizard, offers to create the task (or to
  update it, when its text changed). The administrator confirms with their DSM password;
  the task is created with that text, owned by root, on the Boot-up event, and run at once.
  DSM 7.2 creates it through `SYNO.Core.EventScheduler.Root` with the password token, DSM
  7.0 and 7.1 through `SYNO.Core.EventScheduler`. The password field is emptied before the
  wizard goes on, so it never reaches the package scripts.
- **Uninstall:** a step deletes the task.
- **Manual setup:** the step also explains how to create the task by hand. The script ships
  as `scripts/root_scheduled_task`, owned by root on the NAS, and the run command checks its
  sha256 before running it.

The script's text **is** the task command: root never runs a file the package can change.
Write it with that in mind:

- It runs once from the install wizard, **before** the package is installed, then at every
  boot: wait for `/var/packages/<package>/INFO`, or do nothing until it is there.
- A script that keeps running must detach itself (`setsid sh -c '...' &`), or Task
  Scheduler waits for it.
- Never run, as root, a file under `target/` or `var/` (the package user owns them), and
  never write as root into a directory the package user controls: a symlink there would
  send the write anywhere. Do such work as the package user
  (`su -s /bin/sh sc-<package> -c ...`).
- DSM refuses a `%` in a task command, and the build stops on one: write `$(printf '\045')`.

The step is added to the wizards the package ships, generates or does not have, in every
language file, in English. A wizard written by a script (`install_uifile.sh`) cannot take
it. `ROOT_SCHEDULED_TASK_NAME` names the task (default: the package name). Below DSM 7, where a
package already runs as root, `ROOT_SCHEDULED_TASK` is ignored.

`spk/demoroottask` is a working example: its task appends a line to the package log at each
boot, as the package user, and shows a DSM notification.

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
