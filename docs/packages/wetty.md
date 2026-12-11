# WeTTY

[WeTTY](https://github.com/butlerx/wetty) is a web terminal. This package runs it as a **window in the DSM desktop**: open WeTTY from the main menu to get a shell on your NAS, signed in over SSH as your own DSM user, in a normal DSM window with its own taskbar button. No extra browser tab and no extra port.

!!! note "Package Information"
    - **Maintainer**: @mattcarvercom
    - **Upstream**: [WeTTY](https://github.com/butlerx/wetty) (@butlerx)
    - **License**: MIT

## Requirements

- **SSH enabled:** Control Panel > Terminal & SNMP > Enable SSH service. WeTTY connects to this NAS over SSH; the port is read from `sshd_config`. The install wizard reminds you. If DSM's SSH is off, WeTTY can use SynoCommunity's OpenSSH package instead (see below).
- **Node.js v22** (Synology package, 22.23.4 or newer), installed automatically as a dependency when Package Center can find it.
- The DSM user needs SSH access (administrators have it by default). **Password sign-in only:** you type your DSM password at the `ssh` prompt, and WeTTY cannot use a key or agent. If DSM's SSH server is public-key-only (`PasswordAuthentication no` in `sshd_config`), or is replaced by a key-only SSH server that does not allow passwords from this NAS (see below), WeTTY cannot sign in.
- DSM 7.2 or later (the minimum of Synology's Node.js v22 package).

## Access Control Profile

If you use an Access Control Profile for DSM, open Control Panel > Login Portal > Applications, select **WeTTY**, click Edit, and under *Access Control Profile* choose the same profile you use for DSM. A new application has none, so DSM answers `/wetty/` with "page not found" until you set it. The install wizard mentions this, and opening WeTTY inside DSM shows these steps with a button that opens Login Portal > Applications. A package cannot set this for you: DSM keeps it as an administrator's choice.

![WeTTY in Control Panel > Login Portal > Applications](../assets/images/wetty-login-portal.png)

## Usage

Open **WeTTY** from the DSM main menu. The window connects as the DSM user who opened it; the name is pre-filled and you type your own password. Open as many windows as you like. The window title follows the terminal's title. Right-click WeTTY in the main menu and choose **Open in new window** to get a full-page terminal in its own browser tab.

![WeTTY terminal in a DSM window](../assets/images/wetty-terminal.png)

## How it works

- A small gate (`share/wetty-gate/gate.js`) listens on a unix socket in the package's data directory (owned by the package user and group `http`, no access for anyone else, so only DSM's nginx can reach it), so nothing new is exposed on the network. It starts WeTTY as its own child on a second, private socket that only the package user can reach.
- The package declares a `web-config` / `app-portal` resource, so DSM's own nginx serves `/wetty` from the gate's socket on the normal DSM HTTPS port. The window is therefore same-origin with DSM and works over `https://<ip>:5001` with a self-signed certificate as well as with a real domain.
- Before anything reaches WeTTY the gate runs Synology's `authenticate.cgi` with the browser's DSM cookies, the `X-SYNO-TOKEN` the window sends and the client address nginx reports. This is the check DSM web apps use (`spk/gentoo-chroot` does it in a CGI); DSM's nginx has no `auth_request` and no login option for a proxied path, so it cannot do it. Without a signed-in DSM session the answer is 403 and no process is started; if `authenticate.cgi` is missing, crashes or times out, the answer is 503 (fail closed). Sessions are re-checked while in use, so a DSM logout ends access.
- The DSM user name WeTTY sees is the one the gate verified, passed as `Remote-User`. It pre-fills the prompt; SSH always asks for the password.
- The service runs as the package user `sc-wetty`; your shell runs as you.

## Data

```
/var/packages/wetty/var/
```

Holds the socket and the log (`wetty.log`). There is no configuration.

## Signing in without the password (optional)

The optional **WeTTY Extensions** package (`wetty-exts`, [documentation](https://github.com/mattcarvercom/wetty-exts-spk/blob/main/recipe/docs/packages/wetty-exts.md)) lets the window open your shell without asking for your password again. WeTTY is prepared for it: when the extension is installed and set up, the gate hands the verified DSM session to the extension's `sshpass` stand-in over a private socket (`--proof-socket`), and `/var/packages/wetty/var/ssh-target` ends in `seamless` (for example `22 dsm seamless`). Without the extension nothing changes and WeTTY asks for the password at the SSH prompt.

## Troubleshooting

- **"Sorry, the page you are looking for is not found" (404) when opening WeTTY:** an Access Control Profile is blocking it; see above. The WeTTY window shows a help page with the steps and a Try again button instead of DSM's bare error.
- **WeTTY can't open (502 or no answer):** the service is not answering (just started, or it stopped). Make sure WeTTY is running in Package Center, then press Try again in the window.
- **Window shows a login page asking for a user name:** the browser did not send the pre-fill cookie; type the name.
- **502 right after install or start:** DSM re-renders its nginx config a moment later; reload the window.
- **"Node.js v22 22.23.4 or newer required" in the log:** install or update the Node.js v22 package from Package Center.
- **`Permission denied (publickey...)` right after typing the user name, with no password prompt:** the SSH server on the NAS does not accept passwords, and WeTTY only signs in with a password. Allow password logins on DSM's SSH server (`PasswordAuthentication yes`), or use a normal SSH client instead.
- **Connection refused:** the SSH service is not enabled (or the OpenSSH package's sshd is not running), or its port changed after WeTTY started: restart WeTTY. `/var/packages/wetty/var/ssh-target` shows which sshd the last start chose.

### Using SynoCommunity's OpenSSH package instead of DSM's SSH

WeTTY signs in to whichever sshd is running, and picks it each time the service starts:

1. **DSM's own SSH comes first** when it is listening on this NAS. It keeps DSM's sign-in rules (auto-block, the IP block list, LDAP and domain accounts).
2. **The OpenSSH package's sshd** is used only when DSM's is not listening. WeTTY reads its port from the package's `sshd_config` (`/var/packages/openssh/var/etc/sshd_config` on DSM 7), so any port works. It then also uses the package's own `ssh` client, because that sshd offers only post-quantum key exchange, which DSM's older `ssh` cannot do.

The package's sshd must be running and must allow passwords from this NAS only, which is how WeTTY signs in:

```
Match Address 127.0.0.1,::1
    PasswordAuthentication yes
```

Keep that block after all other settings in the file, check the file with `sshd -t -f <file>`, then reload the package's sshd. Know what you give up: that package is built without PAM, so passwords are checked against `/etc/shadow` without 2FA, auto-block, the IP block list, or LDAP/domain accounts, and by default only members of `administrators` may sign in (`AllowGroups`). WeTTY reads the port when it starts, so restart WeTTY after changing it. The file `/var/packages/wetty/var/ssh-target` shows which sshd the last start chose, for example `22 dsm` or `22022 openssh`.

## Architecture Support

| Architecture | DSM 7.2 | Notes |
|-------------|---------|-------|
| x64 | ✓ | Tested |
| aarch64 | ✓ | Builds; untested on hardware |
| armv7 | ✓ | Builds; untested on hardware |
| armv5, PowerPC, i686 | - | No Node.js v22 package for these |

## Getting Help

- [WeTTY documentation](https://github.com/butlerx/wetty)
- [SynoCommunity issues](https://github.com/SynoCommunity/spksrc/issues)
