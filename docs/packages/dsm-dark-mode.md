---
title: Dark Mode for DSM
description: Dark theme for the DSM desktop, generated on the NAS
tags:
  - packages
  - desktop
  - theme
---

# Dark Mode for DSM

Dark Mode for DSM adds a dark theme to the login page, the desktop and the built-in apps of DSM. The theme is generated on the NAS from the stylesheets DSM loads, so it adapts to DSM and package updates by itself.

## Package Information

| Property | Value |
|----------|-------|
| Package Name | dsm-dark-mode |
| Upstream | [github.com/SoulInfernoDE/synology-dsm-dark-mode](https://github.com/SoulInfernoDE/synology-dsm-dark-mode) |
| License | GPL-3.0 |
| Requires | DSM 7.1 or later, or DSM 6.2.4; any architecture |

The package needs very few privileges: it runs as an unprivileged user, writes only to its own folders and does not change any system files. It has no background daemon and no port of its own.

## Installation

1. Install **Dark Mode for DSM** from Package Center
2. Wait until the theme has been built (a few seconds up to a few minutes, depending on the NAS). If DSM is open in the browser, a notification shows the progress. Reload DSM if it stays light.

!!! note "DSM 6: sign in as an administrator once"
    DSM 6 loads most of its stylesheets only after the login. The theme is therefore completed after the first login of an administrator, which can take a minute or more; a notification shows the progress. Until then, parts of the desktop are hard to read.

!!! note "Package from the GitHub releases"
    The package of the upstream project (`DarkMode`) themes the same pages. Uninstall it first; only one of the two can be installed.

## Choosing the Appearance

Click the half filled circle in the taskbar, or **Open** in Package Center:

| Setting | Effect |
|---------|--------|
| Automatic | Follows the dark mode of your operating system or browser (default) |
| Light | DSM as it is without the package |
| Dark | Always dark |
| Window border | Optional border around windows in a color of your choice, only in the dark theme (off by default) |
| Buttons (shade) | Look of the grey buttons in the dark theme: Subtle, Normal, Strong or Blue (DSM 7 only) |
| Button border | Shows the border of a button always instead of only on hover, optionally in its own color or the one of the window border (DSM 7 only) |

Every DSM user chooses for themselves. The choice is stored in the user's DSM settings and applies in every browser. The login page always follows the operating system, as nobody is signed in there yet.

## How the Theme Is Updated

The theme is rebuilt when the package starts, which includes every restart of the NAS. After each login, the desktop also checks whether DSM or a package has changed its stylesheets, and rebuilds the theme if necessary.

Stopping the package turns the theme off for all users.

## Troubleshooting

### DSM Stays Light

1. Open the menu in the taskbar. While the theme is missing, it says whether the theme is still being prepared or could not be built.
2. With **Automatic**, check that the operating system and the browser use dark mode, or choose **Dark**.
3. Reload the page.

### Theme Was Not Built

Choose **Show log** in the menu in the taskbar (administrators only), or check the log on the command line:

```bash
cat /var/packages/dsm-dark-mode/var/regen.log
```

If the log says that the start page is not reachable, sign in to DSM once as an administrator. The browser then reports the list of stylesheets, and the theme is built from it.

To rebuild the theme, stop and start the package in Package Center.

### Light Areas in an App

Synology Drive, Office, Calendar, Contacts and the login page of Photos stay light: they open in a web page of their own, where DSM does not load the styles of other packages. Online help articles and the form of Support Center come from Synology's servers; their colors are only inverted, so pictures in them look like negatives.

Apps of other packages can bring styles the theme does not cover. Please report them to the [upstream project](https://github.com/SoulInfernoDE/synology-dsm-dark-mode/issues) with the DSM version and the name of the app.
