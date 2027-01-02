---
title: Driftwall
description: Animated wallpapers for the DSM 7 desktop
tags:
  - packages
  - desktop
  - wallpaper
---

# Driftwall

Driftwall shows animated wallpapers on the DSM desktop: a sky that follows the real sunrise and sunset of a city, its real weather, animated gradients, or your own videos and images. An administrator chooses the wallpaper for everyone who signs in; everyone can switch to a still picture or turn it off for themselves.

## Package Information

| Property | Value |
|----------|-------|
| Package Name | driftwall |
| Upstream | [github.com/mkhasson97/driftwall](https://github.com/mkhasson97/driftwall) |
| License | GPL-3.0-or-later |
| Requires | DSM 7.2 or later, any architecture |

The package runs as an unprivileged user and does not change any system files. It has no service and no port of its own.

## Installation

1. Install **Driftwall** from Package Center
2. Reload DSM in the browser
3. Open **Driftwall** from the main menu and choose a wallpaper

!!! note "Package from the developer's own package source"
    The package `Driftwall` (with a capital D) from the developer's own source has the same desktop app. Uninstall it first; only one of the two can be installed. Settings are not carried over.

## Your Own Videos and Images

1. Open **Driftwall**, then the settings (gear), and choose a folder on the **Folder** tab
2. If Driftwall can't read the shared folder yet, it offers to give its user `sc-driftwall` read-only access. You can undo this in **Control Panel** > **Shared Folder** > **Edit** > **Permissions** > **System internal user**
3. Choose a file from the list. Supported are MP4, WebM, JPG, PNG and WebP

The chosen file is copied to the package's data folder under a random name, because the web server can't read shared folders. Anyone who can reach DSM and knows that name can open the copy without signing in.

## Connections to the Internet

| When | Connects to |
|------|-------------|
| Living weather is chosen, or someone searches for a city | [Open-Meteo](https://open-meteo.com), from the NAS |
| An administrator downloads one of the free videos | Wikimedia Commons, from the NAS |

Everything else works without the internet. The free API of Open-Meteo is for non-commercial use.

## Stopping and Uninstalling

Stopping the package brings back the wallpaper of DSM. When you uninstall Driftwall, you can choose to delete its settings and its copies of your wallpapers too. The files in your own folder are never deleted.

## Troubleshooting

### The Wallpaper Does Not Move

- The wallpaper pauses while windows cover it and while the browser tab is hidden
- It stays still if the operating system is set to reduce motion, or if **Still picture** is chosen on the **Personal** tab

### The Desktop Is Slow

Turn on the light mode on the **Look** tab. It draws fewer pixels and fewer pictures per second.

### Problems and Ideas

Please report them to the [upstream project](https://github.com/mkhasson97/driftwall/issues) with the DSM version and the browser.
