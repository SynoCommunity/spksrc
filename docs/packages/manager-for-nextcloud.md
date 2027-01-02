---
title: Manager for Nextcloud
description: Sets up, checks and maintains Nextcloud on DSM
tags:
  - packages
  - web-apps
  - nextcloud
---

# Manager for Nextcloud

Manager for Nextcloud sets up Nextcloud on DSM, checks an existing installation and keeps it in order. Findings are explained in plain words. Before a change there is a preview and a backup, afterwards it can be undone.

It is an independent project, not affiliated with Synology Inc. or Nextcloud GmbH.

!!! warning "Pre-release"
    The upstream project is at 0.x and mostly tested on a virtual DSM 7.4. Make a backup before you let it change an existing installation.

## Package Information

| Property | Value |
|----------|-------|
| Package Name | manager-for-nextcloud |
| Upstream | [github.com/SoulInfernoDE/synology-nextcloud-manager](https://github.com/SoulInfernoDE/synology-nextcloud-manager) |
| License | GPL-3.0 |
| Requires | DSM 7.2 or later on x64, ARMv8 or ARMv7 |
| Port | None, the application opens in DSM |

## Installation

1. Install **Manager for Nextcloud** from Package Center
2. The wizard asks for the password of your DSM account, to create the task described below
3. Open **Manager for Nextcloud** in the main menu. Only members of `administrators` can use it

To set up a new Nextcloud, install **Container Manager** first, and for the way with Web Station also **Web Station** and **PHP 8.3** or **8.4**.

!!! note "Package from the GitHub releases"
    The package of the upstream project (`NCManager`) has the same application. Only one of the two can be installed. Its settings are not taken over; Nextcloud itself is not affected by a change of the package.

## The Task in Task Scheduler

The package runs without root. Settings of Web Station, PHP, the web server, permissions and kernel values need more, so the wizard creates the boot-up task `manager-for-nextcloud-bootup`. It runs a helper as root, which

- accepts requests only from the account of the package, over a local socket,
- knows a fixed list of requests and checks every path in them,
- is started only if the program has the checksum it was built with.

Without the task the manager can show what it knows, but neither check nor change anything.

## Uninstalling

The wizard deletes the task. Nextcloud, its data and all changes the manager made stay as they are. With **Delete the data** the wanted settings and the history of changes go as well. Passwords the manager made up for a database or Redis stay in `/usr/local/etc/ncmanager`, readable by root only, as Nextcloud still needs them.

## Nextcloud From the SynoCommunity Package

The package `nextcloud` runs its installation with an account of its own and takes care of updates itself. The manager lists such an installation, but neither checks nor changes it. It is meant for installations it set up itself and for those set up by hand in Web Station or in containers.

## Troubleshooting

### The Helper Does Not Answer

Run the task `manager-for-nextcloud-bootup` in **Control Panel > Task Scheduler**. If it is missing, install the package again and enter your password in the wizard. The settings are kept.

### Log

```bash
cat /var/packages/manager-for-nextcloud/var/manager-for-nextcloud.log
```

The application can also make an anonymized diagnostic report and show what is in it. Please attach it when you [report a problem](https://github.com/SoulInfernoDE/synology-nextcloud-manager/issues).
