---
title: dsmagnet
description: Phone web app for Download Station
tags:
  - download
  - torrent
  - web
---

# dsmagnet

dsmagnet is a small web app that makes Synology's Download Station usable from a phone: paste a magnet link or a URL, choose the folder, then follow, pause, resume and remove the downloads. Download Station does all the downloading.

## Package Information

| Property | Value |
|----------|-------|
| Package Name | dsmagnet |
| Upstream | [github.com/vjt/dsmagnet](https://github.com/vjt/dsmagnet) |
| License | MIT |
| Requires | DSM 7.2 or later, Download Station; any architecture |

The package holds static files only (HTML, CSS and JavaScript), served by DSM itself. It has no daemon and no port of its own, and talks to Download Station through DSM's Web API with the DSM login of the user.

## Installation

1. Install **dsmagnet** from Package Center (Download Station is installed with it if missing)
2. Open it from the DSM main menu, or at `https://your-nas:5001/webman/3rdparty/dsmagnet/index.html` (use the HTTPS port of your DSM)

A browser that is already logged in to DSM is not asked for a password. Every DSM user who can use Download Station sees their own downloads.

## On the Phone

1. Open the address above in the phone's browser, over HTTPS
2. Choose **Share → Add to Home Screen** (iPhone) or **Add to Home screen** (Android)
3. Open dsmagnet from the Home Screen and log in once: on the iPhone a Home Screen app keeps its own login, separate from Safari's

Over plain HTTP the **Paste from clipboard** button and the offline start are missing, because browsers allow them on HTTPS only.

## Limits

- Magnet links and `http(s)` URLs only, no upload of `.torrent` files
- No search
