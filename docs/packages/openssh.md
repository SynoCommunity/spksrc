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

**DSM 7:** DSM 7 does not allow packages to run services as root, which sshd needs, so the package cannot be started from Package Center. The last step of the installation wizard instead creates two root Task Scheduler tasks, after you confirm with your DSM password (asked on DSM 7.2 and later):

- `openssh-bootup` (event Boot-up): starts sshd. The framework's install guard runs it once the package is installed, so sshd starts as soon as the installation finishes.
- `openssh-shutdown` (event Shutdown): stops sshd.

The wizard always creates or updates the tasks. If DSM refuses them, the next page shows how to create them by hand in **Control Panel** > **Task Scheduler**.

Package Center shows no **Run** button and no "Running" state for this package on DSM 7: the tasks start sshd, not Package Center. It does not mean the package is stopped.

On first start the task generates a host key and a default `sshd_config`. Then test from another machine:

```bash
ssh -p 22022 your-username@your-nas-ip
```

!!! info "What the root task protects"
    The package's files belong to the package user, but sshd runs as root. Before starting sshd, the boot-up task therefore makes the package folder (`/var/packages/openssh/target`: binaries and libraries) and the configuration folder (`/var/packages/openssh/var/etc`) owned by root, and refuses to start if the configuration folder holds a symbolic or hard link. The shutdown task hands the configuration folder back to the package user, so that the uninstall wizard can erase it. The tasks log to `/var/log/packages/openssh.log`.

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
3. Test on port 22022 (see above) and disable DSM's SSH only once that works. A successful login on DSM's port 22 does not prove the key is installed, as DSM falls back to the password: `ssh -v` shows `Authenticated ... using "publickey"` or `"password"`.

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

1. Edit `Port` in the configuration file above, as root (`sudo vi ...`): on DSM 7 the file belongs to root while sshd runs
2. Restart the server: on DSM 7 select the `openssh-bootup` task in **Control Panel** > **Task Scheduler** and click **Run** (it restarts sshd); on DSM 6 restart the package in Package Center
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

- **Upgrade:** the upgrade wizard starts the framework's install guard, which waits for the new version to be installed, updates the tasks and runs `openssh-bootup`, which restarts sshd.
- **Uninstall:** the uninstall wizard runs `openssh-shutdown`, which stops sshd, then deletes the tasks.

## Usage

### Using this package's `ssh` on the NAS

The package links `scp`, `sftp`, `ssh`, `ssh-add`, `ssh-agent`, `ssh-copy-id`, `ssh-keygen` and `ssh-keyscan` into `/usr/local/bin`. DSM's `PATH` lists `/usr/bin` first, so a plain `ssh` on the NAS is still DSM's OpenSSH 8.2, which cannot negotiate the post-quantum key exchange. On the NAS, run `/usr/local/bin/ssh`.

`ssh-copy-id` copies a public key to another host's `authorized_keys`. It runs `ssh` from `PATH`, so to reach a post-quantum-only server from the NAS, put this package's client first: `PATH=/usr/local/bin:$PATH ssh-copy-id -p 22022 user@host`.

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
3. On DSM 7, check the tasks' log: `sudo tail /var/log/packages/openssh.log`
4. sshd logs to syslog: `sudo tail /var/log/auth.log`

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
