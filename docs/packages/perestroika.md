---
title: Perestroika
description: A docker-compose.yml for every container on the NAS
tags:
  - packages
  - desktop
  - docker
---

# Perestroika

Perestroika writes a `docker-compose.yml` for the containers you already have, including the ones created by hand in Container Manager. It is useful before you move to another NAS or reinstall DSM. It only reads: it never changes containers, Docker or DSM, and it writes files only where you choose.

## Package Information

| Property | Value |
|----------|-------|
| Package Name | perestroika |
| Upstream | [github.com/morcatt-labs/perestroika](https://github.com/morcatt-labs/perestroika) |
| License | GPL-3.0 |
| Requires | DSM 7.2 or later with Container Manager, any architecture |

The package has no service and no port of its own. It runs its scripts with DSM's own Python 3 (`/usr/bin/python3`).

!!! note "Package from the GitHub releases"
    The upstream package is named `Perestroika` and registers the same DSM app. Uninstall it first; only one of the two can be installed. It keeps nothing but its settings, so set those again in the new one.

## For Administrators Only

- Only members of the `administrators` group can open Perestroika.
- It reads the containers, images and networks through Container Manager, and saves files through File Station, with the DSM session of the administrator who is signed in. The package itself has no access to Docker or to your shared folders.

## Exporting Containers

1. Open **Perestroika** from the main menu.
2. Tick the containers you want.
3. Choose **Preview** to read the files, **Download** to get them on your computer, or **Save to NAS** to write them to a shared folder.

With **One file each**, every container gets its own folder with a `docker-compose.yml`. **One file for all** puts the chosen containers in one file, for example an app and its database.

If a file is already there, Perestroika asks before it replaces it. Files you don't replace stay as they are, and the new one is saved next to them as `docker-compose.perestroika.yml`.

Containers marked **Made with compose** already have a compose file. **Preview** can show that original file and the differences from the running container.

## Passwords and Keys

**Hide secrets** is on by default. Passwords, tokens and keys are replaced with `${NAME}` in the compose file and listed in an `.env` file next to it. Their values stay empty unless you turn on **Put their values in .env**; keep that file private.

Secrets are found by their names, such as `DB_PASSWORD` or `--api-token`. One with an unusual name can be missed, so read the file before you share it.

## What Isn't in the File

- The data in your folders and volumes. Copy it yourself.
- The images. Docker downloads them again; an image without a name has to be built or saved first.

Notes at the top of each file say what to do first on the other NAS, such as creating a network.

## Troubleshooting

### No Containers Are Listed

Install or start Container Manager in Package Center, then choose **Check again**. Containers that belong to DSM packages are hidden until you turn on **Show package containers**.

### Getting Help

- **Diagnostics** in Perestroika checks DSM and Container Manager, and can copy a report without container names or addresses.
- Report problems to the [upstream project](https://github.com/morcatt-labs/perestroika/issues).
