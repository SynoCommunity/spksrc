# AdGuard Home

[AdGuard Home](https://adguard.com/en/adguard-home/overview.html) is a
network-wide DNS server for blocking ads and trackers.

## Installation

Install AdGuard Home and leave **Run after installation** checked.

On DSM 7, the install wizard asks for your DSM administrator password once to
create the temporary root install guard. After the package files are installed,
the guard:

- gives the AdGuard Home binary the network capabilities it needs for DNS;
- creates the root boot-up task; and
- removes itself.

No manual `setcap` command, Task Scheduler setup, or root privilege-file change
is needed.

On DSM 6, which does not ship `setcap`, the service runs as root instead. No
root setup step or Task Scheduler task is needed.

## First Setup

Open the AdGuard Home web interface on the package's port, for example:

```text
http://192.168.0.2:6053/
```

The setup wizard defaults to port `6053`, the DSM package port. Complete the
setup there. DNS then listens on port `53`.

AdGuard Home conflicts with DSM's DNS Server and DHCP Server packages. They
must be stopped or disabled before AdGuard Home can use those ports.

## Configuration and Data

- Configuration: `/var/packages/adguardhome/var/AdGuardHome.yaml`
- Filter data and runtime state: `/var/packages/adguardhome/var/data/`
- Log: `/var/packages/adguardhome/var/adguardhome.log`

## Root Capabilities

On DSM 7, the service runs as the `sc-adguardhome` package user. A root boot-up
task applies `CAP_NET_BIND_SERVICE` and `CAP_NET_RAW` to the installed binary
after install, after upgrades, and at every boot. The service waits for that
task before starting.

If you decline the root setup, or DSM fails to create the task, run the manual
fallback from SSH:

```bash
/var/packages/adguardhome/target/bin/adguardhome-fix
```

The `/usr/local/bin/adguardhome-fix` link is also available. The script
applies the same capabilities and restarts the package.

On DSM 6, the service runs as root and no capability setup or boot-up task is
required.

## Updates

On DSM 7, do not stop the package or apply capabilities manually before an
update. The install guard reapplies them after the new package files are
installed, and the boot task reapplies them at every boot.

## Troubleshooting

- **The package does not start or cannot bind port 53:** on DSM 7, confirm the
  scheduled task was created, or run `adguardhome-fix` from SSH.
- **The first page is not available:** open the DSM address with port `6053`;
  the setup wizard starts there.
- **Ads are not blocked:** check that clients use this NAS as their DNS server
  and that browser DNS-over-HTTPS/secure DNS is disabled.
