# Radarr, Lidarr & Prowlarr

Radarr, Lidarr, and Prowlarr are Servarr applications. Each is maintained in its own upstream repository and they share the NzbDrone-derived .NET codebase.

## Architecture Support

The newer .NET packages provide many benefits, but unfortunately not all architectures are supported. If you are unsure what architecture your NAS is running, check the [Architecture per Synology model](../reference/architectures.md) page.

Radarr 7 and Prowlarr 3 use the .NET 10 runtime and require DSM 7.2 or later (glibc 2.27 or newer). DSM 7.0 and 7.1 are not supported.

## Known Issues

### Unable to Update Radarr

It's a known issue when running multiple *arr applications. Stopping Sonarr then updating Radarr resolves the issue.

Related: [#4679](https://github.com/SynoCommunity/spksrc/issues/4679), [#4621](https://github.com/SynoCommunity/spksrc/issues/4621)

### rtd1296 (armv8) Devices and Mono

Radarr, Lidarr, and Prowlarr .NET versions should work correctly.

### Radarr on DS715 (alpine) - "Killed" or "terminated with status 1"

This CPU architecture is not supported at the moment. See [#4546](https://github.com/SynoCommunity/spksrc/issues/4546) and [#4793](https://github.com/SynoCommunity/spksrc/pull/4793).

## Alternative Options

### Docker (aarch64)

If your NAS supports Docker, you can use Docker images instead:

- [Docker ARM Synology Guide](https://wiki.servarr.com/Docker_ARM_Synology)
- [Docker Guide](https://wiki.servarr.com/docker-guide)
- [TRaSH Guide for Synology](https://trash-guides.info/Hardlinks/How-to-setup-for/Synology/)

### Servarr Team Packages

The Servarr Team also creates and maintains Synology Packages:
[Servarr Synology Packages](https://wiki.servarr.com/en/synology-packages)
