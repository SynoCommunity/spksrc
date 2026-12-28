---
title: WebDAV Turbo
description: Fast WebDAV server that signs in with DSM accounts
tags:
  - packages
  - sync
---

# WebDAV Turbo

!!! note "Package Information"
    - **Maintainer**: @alirz1
    - **Upstream**: [WebDAV Turbo](https://github.com/alirz1/webdavturbo)
    - **License**: MIT
    - **Architectures**: 64-bit models only, DSM 7.2 or later

WebDAV Turbo publishes shared folders over WebDAV, for phones, computers, rclone
and ownCloud/Nextcloud-style sync apps. It is a network-facing service, so read
the notes below before exposing it beyond your LAN.

## Installation

The wizard asks for the shared folder to publish (default `webdav`, created if
missing) and the DSM group that gets read/write access (default
`administrators`). Default ports are **5015** (HTTP) and **5016** (HTTPS).

## Signing in

Users sign in with their DSM user name and password, checked against the local
DSM web server. Successful sign-ins are cached for **10 minutes**. After that a
remembered password is still accepted for a **12-hour stale window** while it is
re-checked in the background, so an idle client does not wait for a DSM login.
Changing a DSM password or disabling an account can therefore take up to
12 hours to take effect for a client that keeps connecting. Repeated failures lock the client out temporarily.

By default (`auth.insecure_basic: lan`) Basic authentication over **plain HTTP**
is accepted only from loopback, private, link-local and `100.64.0.0/10`
addresses plus any `auth.lan_networks` you add (for example a WireGuard
subnet). From anywhere else, use HTTPS. Set it to `never` to require HTTPS
everywhere.

## TLS

HTTPS uses a self-signed certificate created on first start (`tls_cert: auto`),
so clients will warn about it. Set `listen.tls_cert` and `listen.tls_key` to
PEM files to use your own certificate.

## Share permissions

Each share lists users, `@groups` or `*` under `access.rw` and `access.ro` in
the configuration file. The package runs as the unprivileged `sc-webdavturbo`
user, so the shared folder must also be readable (and, for writing, writable) by
that user in **Control Panel > Shared Folder > Permissions**; the wizard grants
this for the folder it creates.

## Settings app

Administrators can open **WebDAV Turbo** from the DSM main menu to manage the
server settings. Restart the package after configuration changes. The configuration
file is `/var/packages/webdavturbo/var/webdavturbo.yaml` and is kept on upgrade.

## Firewall and ports

The package registers its default ports (5015 and 5016) with the DSM firewall.
If you **change a port**, the DSM firewall rule and any router port forward do
not follow: update them in **Control Panel > Security > Firewall**, or the new
port will be blocked.

## Logs

`/var/packages/webdavturbo/var/webdavturbo.log`
