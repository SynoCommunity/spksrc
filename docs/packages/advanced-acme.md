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
2. Install **Advanced ACME**
3. Open **Advanced ACME** from the main menu and follow the assistant

Installing certificates in DSM needs one administrator sign-in. By default it creates the task **Advanced ACME** in Task Scheduler, and no account is stored. This also works when DSM enforces 2-step verification for all administrators. DSM starts the task at boot; it runs as root and installs the certificates that Advanced ACME hands over. A dedicated or an existing DSM account can be used instead.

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

### Certificate Is Not Installed in DSM

Check under **Settings** that the DSM task or account is set up. The task **Advanced ACME** must be enabled in **Control Panel** > **Task Scheduler**.

## Uninstallation

The uninstall wizard asks whether to delete the stored access data and certificates of Advanced ACME. Certificates installed in DSM remain, but are no longer renewed. The DSM task removes itself after about two minutes.

## Related Packages

- [Caddy](caddy.md) - Web server with automatic HTTPS
