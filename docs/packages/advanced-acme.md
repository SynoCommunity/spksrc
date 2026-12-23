---
title: Advanced ACME
description: Automatic SSL certificates for DSM with a guided assistant
tags:
  - packages
  - security
  - certificates
  - acme
---

# Advanced ACME

Advanced ACME requests SSL certificates with [acme.sh](https://github.com/acmesh-official/acme.sh), installs them in the DSM certificate manager and renews them automatically. An assistant in DSM guides through the setup.

## Package Information

| Property | Value |
|----------|-------|
| Package Name | advanced-acme |
| Upstream | [SoulInfernoDE/synology-advanced-acme](https://github.com/SoulInfernoDE/synology-advanced-acme) |
| License | GPL-3.0 |
| Architectures | all (noarch) |

## Prerequisites

- DSM 7.2 or later
- A domain whose DNS provider has an API supported by acme.sh (200+ providers), or a second domain at such a provider (DNS alias)
- A certificate provider: IONOS SSL, Let's Encrypt, ZeroSSL or any other ACME server, also with External Account Binding (EAB)
- A DSM administrator for the setup

The NAS does not need to be reachable from the internet: domains are validated through DNS (DNS-01).

## Installation

1. Add the SynoCommunity repository to Package Center, see the [Installation Guide](../user-guide/installation.md)
2. Install **Advanced ACME**. The wizard asks for your DSM password once, to create the scheduled task described below
3. Open **Advanced ACME** from the main menu and follow the assistant

### Scheduled Task

DSM allows only root and administrators to install certificates. The installation wizard therefore creates the task **advanced-acme-bootup** in Task Scheduler. DSM starts it at boot; it waits in the background as root and installs the certificates that Advanced ACME hands over. No DSM account is stored, and it also works when DSM enforces 2-step verification for all administrators. The uninstall wizard deletes the task.

If you untick the box in the wizard, the next page shows how to create the task by hand. Without the task, Advanced ACME can use a DSM account instead: one of its own or an existing one, under **Settings**.

## Usage

- **Certificates** shows every certificate with its expiry date, next renewal and target in DSM. Renewed certificates replace the same certificate in DSM, so the services assigned to it stay assigned.
- **Renewal** runs twice a day in the background, by default 30 days before a certificate expires.
- **Expert** is an acme.sh console in the browser. The same is available over SSH:
  ```bash
  sudo advanced-acme acme --list
  ```

acme.sh is updated together with this package.

## Files

| Path | Content |
|------|---------|
| `/var/packages/advanced-acme/var/acme` | Certificates, keys and acme.sh settings |
| `/var/packages/advanced-acme/var/logs/service.log` | Log of the renewal service |

## Package from GitHub

The upstream project also publishes its own package, named `AdvancedACME`. DSM refuses to install one while the other is installed, and Package Center treats them as different packages, so neither is offered as an update of the other. Settings and certificates of Advanced ACME are not carried over when you switch; certificates that are already installed in DSM stay there, but are no longer renewed until you set them up again.

## Troubleshooting

### Request Fails

Open **Show technical details** below the failed job for the acme.sh log. Common causes are explained above it.

### DNS Record Is Not Found

If the network blocks DNS-over-HTTPS, the check for the DNS record cannot finish. Set a fixed waiting time in the DNS step of the assistant instead.

### DNS Account With 2-Factor Authentication

The plugins for INWX, cyon and 1984 Hosting can create the codes themselves from the shared secret of the 2-factor authentication; the tool they need is included. The secret is then stored next to the password on the NAS. Safer is a separate user at the provider that may only change DNS entries.

### Certificate Is Not Installed in DSM

**Settings** shows how certificates get into DSM. With the scheduled task, **advanced-acme-bootup** must exist and be enabled in **Control Panel** > **Task Scheduler**; select it and click **Run** to start it without a reboot. If it is missing, reinstall the package and keep its data.

## Uninstallation

The uninstall wizard asks whether to delete the stored access data and certificates of Advanced ACME. Certificates installed in DSM remain, but are no longer renewed.

## Related Packages

- [Caddy](caddy.md) - Web server with automatic HTTPS
