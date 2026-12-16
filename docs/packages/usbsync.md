---
title: USB Sync
description: Sync NAS shared folders to and from USB/eSATA drives with rsync
tags:
  - backup
  - rsync
  - usb
---

# USB Sync

USB Sync copies NAS shared folders to and from USB and eSATA drives with rsync, from a web interface. It can save sync jobs, run them on a schedule or as soon as a known drive is plugged in, and eject the drive when the sync is done.

## Package Information

| Property | Value |
|----------|-------|
| Package Name | usbsync |
| Upstream | [alirz1/usbsync](https://github.com/alirz1/usbsync) |
| License | BSD-3-Clause |
| Web Interface | `https://<nas>:5001/usbsync/` (DSM 7.2+), `https://<nas>:8765/` (DSM 7.0/7.1) |
| Minimum DSM | 7.0 |

## Features

- Two-pane picker: NAS shared folders on one side, the attached USB/eSATA drive on the other, in either direction (NAS to USB or USB to NAS)
- Dry-run preview with a per-file report (new, updated, to delete, unchanged)
- Comparison rules mapped to rsync options (size and date, size only, checksum, skip existing, size and date filters, exclude patterns)
- Optional mirror mode (`--delete`), off by default
- Saved jobs with daily or weekly schedules, or started when their drive is plugged in
- Pause, resume and cancel, parallel runs, and resume of interrupted large files
- Optional auto-eject when a sync finishes
- Email (Gmail SMTP) and Pushbullet notifications
- Password-protected export and import of all settings and jobs

USB Sync runs the rsync bundled with the package (from `cross/rsync`), not the rsync shipped with DSM.

## Installation

1. Install USB Sync from Package Center.
2. Give the package user access to the folders it should sync (see [Permissions](#permissions)).
3. Open USB Sync from the DSM main menu.

## Web Interface

The web interface is only served over HTTPS, so your DSM password is never sent in clear. Open it with the **USB Sync** entry in the DSM main menu, which goes to the right address for your DSM version. Package Center installs the build made for your DSM version.

**DSM 7.2 and later:** USB Sync is served by DSM's own web server, on DSM's HTTPS port:

```
https://your-nas-ip:5001/usbsync/
```

Use your own DSM HTTPS port if you changed it. USB Sync itself listens only on a unix socket in its data folder that only DSM's web server can reach. Nothing listens on the network, so the package opens no port and adds no firewall entry.

**DSM 7.0 and 7.1:** DSM cannot forward a path to a package before 7.2, so USB Sync serves HTTPS itself on port 8765:

```
https://your-nas-ip:8765/
```

It uses a self-signed certificate created on first start (`tls/cert.pem` and `tls/key.pem` in the data folder), so the browser warns the first time. You can replace both files with your own certificate and restart the package. The package adds a **USB Sync** service entry (8765/tcp) for the DSM firewall; if the firewall is on, allow it in **Control Panel > Security > Firewall**.

### Access Control Profile

If you use an Access Control Profile for DSM, open **Control Panel > Login Portal > Applications**, select **USB Sync**, click **Edit**, and under **Access Control Profile** choose the same profile you use for DSM. A new application has none, so DSM answers `/usbsync/` with "page not found" until you set it. A package cannot set this for you.

### Sign-in

USB Sync uses DSM accounts. Sign in with a DSM user that is a member of the **administrators** group; other accounts are refused. Two-factor authentication is supported.

Sign-in is **required by default** (Settings > **Require DSM sign-in**). If you turn it off, clients on the local network, a VPN or Tailscale (100.64.0.0/10) and localhost can use USB Sync without signing in. The client address is the one DSM's web server saw the connection come from (it passes it to USB Sync in `X-Real-IP`, which a client cannot set); `X-Forwarded-For` is not trusted. Requests from public addresses always need a DSM administrator sign-in, whatever this setting is. After five failed sign-ins in ten minutes, the client's address is locked out for a while.

## Permissions

The service runs as the unprivileged package user `sc-usbsync`. It can only read and write the folders that this user has been given access to, and it does not copy file ownership or ACLs.

Grant access in **Control Panel > Shared Folder**: edit each shared folder to sync, open **Permissions**, choose **System internal user**, and give `sc-usbsync` **Read/Write** (or **Read only** for a folder that is only ever a source).

Do the same for the external drive's shared folder (`usbshare1`, `usbshare2`, ..., or `satashare1`, ... for eSATA) while the drive is attached. Folders the package user cannot read are shown with a lock icon in the picker.

## Usage

### Sync

1. On the **Sync** page, choose the direction and the drive.
2. Tick the source folders and pick one destination folder. Unticking a sub-folder inside a ticked folder excludes it.
3. Choose the comparison rule and options. **Mirror** deletes files at the destination that are not in the source, so run a **Preview** first.
4. Click **Sync now**, or save the setup as a job.

### Jobs and Schedules

Saved jobs keep their folders, exclusions and options and can be edited while their drive is unplugged. Each job can run on a daily or weekly schedule. The **Jobs** tab can also show the plain rsync command(s) a job runs.

### Auto-run

A job with **Run when the drive is plugged in** starts when its drive is attached:

- Drives are identified by a hardware ID read from sysfs (USB vendor, product and serial, or model and size) plus the partition, not by the mount slot. A job only starts for its own drive, even if the drive mounts as `usbshare2` instead of `usbshare1`.
- USB Sync checks for new drives every 5 seconds. Drives already attached when the service starts are not treated as plugged in.
- When the drive appears, a notification "usbsync will start in N seconds" names the drive and job. After the delay (default 60 seconds, 0 to 3600, set in Settings) the job starts. The run can be cancelled from the **Activity** page during the wait.
- Auto-run can be switched off for all jobs in Settings.

### Auto-eject

**Eject the USB drive when a sync finishes** (Settings) applies to all jobs. DSM only lets administrators eject drives, and the package user is not one, so USB Sync asks DSM to eject the drive through the DSM Web API signed in with a DSM administrator account saved in Settings:

- The account is checked when it is saved. With two-factor authentication, enter the code once; DSM then trusts USB Sync with a device token, and later ejects need no code.
- The eject is skipped for previews, cancelled runs, and while another job is using the drive or waiting to start on it.
- The result is added to the run log and to the notification.

The same saved account is used by the **Eject** button on the drive pane.

### Notifications

Gmail (SMTP with an app password) and Pushbullet can be set up in Settings, with separate switches for successful syncs, syncs with warnings and failed syncs. Scheduled and plugged-in runs always notify, subject to these switches; runs started by hand notify only when the job's **Send notification upon completion** box is ticked.

## Security Notes

!!! warning "Secrets are stored in plain text"
    The auto-eject DSM administrator password, the DSM trusted-device token, the Gmail app password and the Pushbullet token are stored in plain text in `settings.json` in the package's data folder. The file has mode 600 and is readable only by the package user (and root). Use a dedicated DSM administrator account for auto-eject if you prefer, and remove the saved account in Settings when you no longer need auto-eject.

Settings exports encrypt these secrets with a backup password you choose (AES-256-GCM). Jobs and other settings in the export stay readable.

## Files

Data, jobs, history and logs are kept in `/var/packages/usbsync/var/` and survive upgrades. The package needs DSM 7.0 or later, so there is no DSM 6 location.

| File | Contents |
|------|----------|
| `settings.json` | Settings, including the secrets above |
| `jobs.json` | Saved jobs |
| `history.json` | Last 50 runs |
| `logs/` | Per-run logs and file reports |
| `run/usbsync.sock` | Socket DSM's web server forwards `/usbsync/` to (DSM 7.2+) |
| `tls/` | Self-signed certificate for port 8765 (DSM 7.0/7.1) |

## Troubleshooting

- **"Sorry, the page you are looking for is not found" (404):** an Access Control Profile is blocking `/usbsync/`; see [Access Control Profile](#access-control-profile).
- **502 Bad Gateway:** the service is not running, or DSM has not yet reloaded its web server after an install or start. Make sure USB Sync is running in Package Center and reload the page after a few seconds.

## Related Packages

- [Rclone](rclone.md) - Sync to cloud storage
- [BorgBackup](borgbackup.md) - Deduplicating backups
