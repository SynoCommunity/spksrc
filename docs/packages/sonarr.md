# Sonarr

[Sonarr](https://sonarr.tv/) is a PVR for newsgroup and torrent users.

## Architecture Support

The newer .NET packages provide many benefits, but unfortunately not all architectures are supported. If you are unsure what architecture your NAS is running, check the [Architecture per Synology model](../reference/architectures.md) page.

## Known Issues

### rtd1296 (armv8) Devices and Mono

Sonarr v4 .NET core versions should work correctly.

Sonarr v3 is end of life and not supported by the Sonarr Team.

## Alternative Options

### Docker (aarch64)

If your NAS supports Docker, you can use a Docker image instead. See the [TRaSH Guide for Synology](https://trash-guides.info/Hardlinks/How-to-setup-for/Synology/) for setup guidance.
