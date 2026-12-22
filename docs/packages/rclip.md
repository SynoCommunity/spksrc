---
title: rclip
description: grep for images – local, offline image search for the terminal
tags:
  - packages
  - media
---

# rclip

!!! note "Package Information"
    - **Maintainer**: @yurijmikhalevich
    - **Upstream**: [rclip](https://github.com/yurijmikhalevich/rclip)
    - **License**: MIT

rclip is a command-line tool that searches photos by text or by a similar image, using a CLIP model that runs on the
NAS. It searches folders where the photos already are, with no import and no server.

## Installation

### Prerequisites

- DSM 7.2 or later
- An x64 or aarch64 NAS
- SSH access
- The **User Home** service (Control Panel › User & Group › Advanced › User Home)

### Via Package Center

1. Add the SynoCommunity repository to Package Center
   - See [Installation Guide](../user-guide/installation.md)
2. Search for "rclip"
3. Click **Install**

## Usage

Over SSH, go to a folder of photos and search it:

```bash
cd /volume1/photo
rclip "an orange cat"
```

The first run in a folder downloads the model and indexes the folder's images, which takes a while on large photo
libraries; later runs index only new and changed images. See the
[usage guide](https://github.com/yurijmikhalevich/rclip#usage) for the other options.

### Data Location

rclip keeps its model and indexes in `~/.local/share/rclip`.

## Troubleshooting

**Error: "the home directory /var/services/homes/USER, where rclip keeps the model and index, doesn't exist"**

- Cause: the User Home service is off, so the home folder doesn't exist.
- Solution: turn on the User Home service.

### Getting Help

- [rclip discussions](https://github.com/yurijmikhalevich/rclip/discussions/new/choose)
- [SynoCommunity issues](https://github.com/SynoCommunity/spksrc/issues) for packaging problems

## Architecture Support

| Architecture | DSM 7.2+ | Notes |
|-------------|----------|-------|
| x64 | ✓ | |
| aarch64 | ✓ | |
| armv7 | - | rclip supports only 64-bit x86 and ARM |

## See Also

- [ImageMagick](imagemagick.md)
- [Category Index](../packages/index.md)
- [rclip documentation](https://github.com/yurijmikhalevich/rclip#readme)
