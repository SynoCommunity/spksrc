---
title: OpenSSH
description: OpenSSH server and client with post-quantum key exchange
tags:
  - network
  - security
  - ssh
  - post-quantum
---

# OpenSSH

!!! note "Package Information"
    - **Maintainer**: @auras
    - **Upstream**: [OpenSSH](https://www.openssh.com/)
    - **License**: BSD-style

An up-to-date OpenSSH server and client. DSM ships OpenSSH 8.2, which cannot negotiate the post-quantum hybrid key exchange `mlkem768x25519-sha256`. This package provides a current OpenSSH (10.x) that does, and can replace DSM's SSH service.

The server defaults to:

- Key exchange: `mlkem768x25519-sha256`, `sntrup761x25519-sha512` (post-quantum hybrids only)
- Public key authentication only (no passwords)
- Port **22022**
- Only members of the `administrators` group may log in

!!! warning "Built without PAM"
    Authentication uses local users and `authorized_keys` only. DSM passwords, two-factor authentication and LDAP/domain users are **not** supported.

## Installation

### Prerequisites

- DSM 6.2.4 or later
- A local DSM user in the `administrators` group with the user home service enabled and a public key in `~/.ssh/authorized_keys` (see [Add your public key](#add-your-public-key))
- Your SSH client must support `mlkem768x25519-sha256` (OpenSSH 9.9 or later)

### Via Package Center

1. Add the SynoCommunity repository to Package Center
   - See [Installation Guide](../user-guide/installation.md)
2. Search for "OpenSSH"
3. Click **Install**

### Start the server

**DSM 6:** the package runs sshd as root and is started from Package Center. No further setup is needed.

**DSM 7 (required):** DSM 7 does not allow packages to run services as root, which sshd needs. The package therefore cannot be started from Package Center. Create a root task instead:

1. Open **Control Panel** > **Task Scheduler**
2. **Create** > **Triggered Task** > **User-defined script**
3. General: name `OpenSSH`, user **root**, event **Boot-up**
4. Task Settings > Run command:
   ```
   /var/packages/openssh/target/share/service-setup.sh start
   ```
5. Save, select the task and click **Run**

On first start the script generates a host key and a default `sshd_config`. Then test from another machine:

```bash
ssh -p 22022 your-username@your-nas-ip
```

!!! warning "The root task runs files owned by the package user"
    On DSM 7 the boot task runs `service-setup.sh` and `sbin/sshd` as root, but the package folder belongs to the package user. Anyone who can write as that user gets root at the next boot. Nothing runs as that user on DSM 7, which limits the risk, but only administrators should be able to act as it.

Keep DSM's own SSH service enabled until the new server works. Afterwards you may disable it in **Control Panel** > **Terminal & SNMP**, and move this server to port 22 (see below).

### Add your public key

This server refuses passwords, so the key has to be added through another route:

1. Enable the user home service (required): **Control Panel** > **User** > **Advanced** > **Enable user home service**. Without it the home directory does not exist and sshd finds no key.
2. Put your public key in `authorized_keys` inside the `.ssh` folder of your home, using either:
    - **File Station**: open `home`, create the `.ssh` folder if needed, and upload or create a file named `authorized_keys` containing your public key (one key per line).
    - **DSM's own SSH** (port 22, accepts the password): `ssh-copy-id -p 22 user@nas`, or by hand:
      ```bash
      mkdir -p ~/.ssh && chmod 700 ~/.ssh
      cat >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys
      ```
3. Test on port 22022 (see above) and disable DSM's SSH only once that works.

If login still fails, check the home directory permissions (`StrictModes`) in Troubleshooting.

## Configuration

### Configuration File

```
/var/packages/openssh/var/etc/sshd_config
```

On DSM 6 the same file is `/var/packages/openssh/target/var/etc/sshd_config`.

Key settings:

| Setting | Description | Default |
|---------|-------------|---------|
| `Port` | Listening port | `22022` |
| `KexAlgorithms` | Allowed key exchanges | `mlkem768x25519-sha256,sntrup761x25519-sha512` |
| `PasswordAuthentication` | Password login | `no` |
| `AllowGroups` | Groups allowed to log in | `administrators` |
| `StrictModes` | Reject keys when `~` or `~/.ssh` is group/world-writable | `no` (see below) |

To allow older clients, append `,curve25519-sha256` to `KexAlgorithms`.

### Changing the port

1. Edit `Port` in the configuration file above
2. Restart the server:
   ```
   sudo /var/packages/openssh/target/share/service-setup.sh stop
   sudo /var/packages/openssh/target/share/service-setup.sh start
   ```
3. Update the DSM firewall rule (**Control Panel** > **Security** > **Firewall**). The package registers `22022/tcp` at install time only, so it does not follow the change.

### Home directory permissions

DSM home folders are group/world-writable by default, which `StrictModes` would reject. The default config therefore sets `StrictModes no`. To tighten this, run `chmod go-w ~ ~/.ssh`, then set `StrictModes yes` and restart.

### Password login from this machine only (WeTTY)

Tools that log in locally with a password, such as WeTTY (it connects to `127.0.0.1` with the user's password), need DSM's own SSH, or this block, once DSM's SSH is turned off. At the end of `sshd_config` there is a commented loopback-only block. Uncomment it and restart the server:

```
Match Address 127.0.0.1,::1
    PasswordAuthentication yes
```

This build has no PAM, so the password is checked against `/etc/shadow`: no two-factor authentication, no auto-block, no LDAP. That is why it is limited to loopback; network logins stay key-only. `KexAlgorithms` cannot be set inside a `Match` block, so the local client must support `mlkem768x25519-sha256` too: use this package's `ssh`, not DSM's.

### Upgrade and uninstall (DSM 7)

The package cannot stop the root sshd started by your Task Scheduler task:

- **Upgrade:** stop sshd before (`service-setup.sh stop`), then run the task or `service-setup.sh start` after. Until then the old version keeps serving.
- **Uninstall:** stop sshd and delete the task first. Otherwise sshd keeps listening until the next reboot and the task points to a script that no longer exists.

### Service control

```
service-setup.sh start | stop | status
```

located in `/var/packages/openssh/target/share/` and run as root.

## Usage

### Post-quantum signature keys

OpenSSH 10.6 added the hybrid `ssh-mldsa44-ed25519` key type, which the server accepts. Some clients disable it by default. Fedora's crypto policy does, for example. Enable it per host in `~/.ssh/config`:

```
Host your-nas-ip
    PubkeyAcceptedAlgorithms +ssh-mldsa44-ed25519
```

The type was named `ssh-mldsa44-ed25519@openssh.com` in OpenSSH 10.5, so keys must match the server version's naming.

## Troubleshooting

### Server does not start

1. Validate the configuration:
   ```
   sudo /var/packages/openssh/target/sbin/sshd -t -f /var/packages/openssh/var/etc/sshd_config
   ```
2. Check that the port is free (another service may use it):
   ```
   sudo netstat -ltnp | grep 22022
   ```
3. sshd logs to syslog: `sudo tail /var/log/auth.log`

### Common Error Messages

**Permission denied (publickey)**

- Cause: the user is not in the `administrators` group, the key is not in `~/.ssh/authorized_keys`, or `StrictModes yes` rejects group/world-writable home folders
- Solution: check these, and see the section on home directory permissions

**no matching key exchange method found**

- Cause: the client lacks `mlkem768x25519-sha256` or `sntrup761x25519-sha512`
- Solution: upgrade the client, or add `curve25519-sha256` to `KexAlgorithms`

### Getting Help

- Check [GitHub Issues](https://github.com/SynoCommunity/spksrc/issues)
- Upstream documentation: [OpenSSH manual pages](https://www.openssh.com/manual.html)

## Architecture Support

Tested on x64 with DSM 7.4. Other architectures are built by CI.

| Architecture | DSM 6 / DSM 7 | Notes |
|-------------|-------|---------|
| x64 | ✓ | Tested on DSM 7.4; DSM 6 untested |

## See Also

- [SSH Access](../user-guide/ssh.md)
- [Category Index](../packages/index.md)
