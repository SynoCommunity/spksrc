---
title: Cattport
description: Docker services and links as tiles in the DSM main menu
tags:
  - packages
  - desktop
  - docker
---

# Cattport

Cattport puts Docker services and any links you choose into the DSM main menu as tiles, so they open like any other DSM app. It reads the list of containers and writes its own menu entries; it never changes Docker or the containers.

## Package Information

| Property | Value |
|----------|-------|
| Package Name | cattport |
| Upstream | [github.com/morcatt-labs/cattport](https://github.com/morcatt-labs/cattport) |
| License | GPL-3.0 |
| Requires | DSM 7.0 or later, any architecture |

The package has no service and no port of its own. It runs its scripts with DSM's own Python 3 (`/usr/bin/python3`).

!!! note "Package from the GitHub releases"
    The upstream package is named `Cattport` and publishes the same menu entries. Uninstall it first; only one of the two can be installed. Export a backup in **Settings** before you switch, then import it in the new one.

## For Administrators Only

Cattport is a tool for trusted administrators:

- Only members of the `administrators` group can open Cattport and change the tiles. Other users only see and open the tiles they are allowed to.
- To read the containers and to write the menu entries and Application Privileges, Cattport uses the DSM session of the administrator who is signed in.
- While Cattport is open, the NAS connects to the address of each tile once a minute to see whether it responds. It also connects when you check an address or look for an icon. When you add a Docker service, or when a tile stops responding or its port changes, it tries the ports of that service on the NAS itself to find its web page. These addresses may be on your local network; for local HTTPS addresses, self-signed certificates are accepted.
- Searching for icons online is off until you turn it on. It sends the app name or website address to the icon providers.

## Docker Tiles Need Container Manager

**Add from Docker** lists the containers through Container Manager, so it has to be installed and running. Without it, you can still add any link by hand. **Diagnostics** shows whether Cattport can read Docker.

## Adding Tiles

1. Open **Cattport** from the main menu.
2. Choose **Add**, then **Add from Docker**, **Add a link** or **Import from another dashboard**.
3. Press **Save to DSM**. Cattport restarts itself once, which closes and reopens its window.

Changes stay in Cattport until you press **Save to DSM**. Other users see them after they reload DSM.

## Who Sees a Tile

| Setting | Who sees the tile |
|---------|-------------------|
| Only admins | Members of `administrators` (default for new tiles) |
| Everyone | Every user, optionally except some users or groups |
| Chosen people | Only the users and groups you pick |
| Hide from the DSM menu | Nobody; the tile stays in Cattport |

Administrators always see every tile.

For **Chosen people** and **Everyone** with exceptions, Cattport writes the matching rules to **Control Panel > Application Privileges** when you save:

- **Chosen people** allows the chosen users and groups.
- **Everyone** with exceptions allows the `users` group and denies the exceptions; in DSM a deny wins over an allow.
- The `users` group contains local accounts only. For domain or LDAP accounts, use **Chosen people**.

Change these rules in Cattport, not in Control Panel: Cattport writes them again at the next save.

Tiles open through Cattport, which checks who is signed in. A user who isn't allowed can't open a tile even with its link.

## Troubleshooting

### A Tile Is Missing From the Main Menu

1. Check that you pressed **Save to DSM** and that **Hide from the DSM menu** is off.
2. Reload DSM in the browser.
3. For another user, check **Who sees this** for the tile.

### Add from Docker Shows a Message Instead of Containers

Install or start Container Manager in Package Center, then choose **Check again**.

### Getting Help

- **Diagnostics** in Cattport checks DSM, the menu, Container Manager and the stored data, and can copy a report without addresses or app names.
- Report problems to the [upstream project](https://github.com/morcatt-labs/cattport/issues).
