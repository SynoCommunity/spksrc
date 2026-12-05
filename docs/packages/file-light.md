# File Light

A disk usage map for the DSM desktop, in the spirit of Filelight and Baobab. Concentric rings show which folders take the space; a list beside them gives exact sizes, and clicking a folder zooms in. It reads sizes through File Station, as the account you are signed in with, so it needs no service and no extra permissions.

!!! note "Package Information"
    - **Maintainer**: @mattcarvercom
    - **Upstream**: [file-light-spk](https://github.com/mattcarvercom/file-light-spk)
    - **License**: MIT

## Requirements

- DSM 7.2 or later
- File Station (a standard DSM package)

## Usage

Open **File Light** from the DSM main menu.

![File Light showing all shared folders](../assets/images/file-light-window.png)

- **Rings and legend:** four levels are drawn at once. The percent bar in front of each folder has the color of its ring. Hover a ring for its name, size and share of the view.
- **Zoom:** double-click a row, click a ring, or use the breadcrumb and the back arrow. Click the middle of the chart to go up. The chevrons expand folders in place.
- **Sort and resize:** click a column header to sort (again to reverse), drag the grip on a column's left edge to resize it, and drag the divider between the list and the chart.
- **Right-click** a row or ring: **Open in File Station**, **Copy path**, **Copy full path** (the volume path).
- **Rescan or stop:** the refresh icon spins while scanning; click it again to stop and keep what was found.
- The status bar shows progress while scanning (folders measured, items listed, time) and the totals when finished.

The page takes its colors, text color and font from the DSM window it sits in, not from the browser's dark setting, so a light DSM stays light and themes that restyle DSM windows are followed.

## How it works

- The package is static files: a page shown in a DSM window. There is no service and nothing runs as root.
- The page lists folders with `SYNO.FileStation.List` and measures each subfolder with `SYNO.FileStation.DirSize`, using the browser's own DSM session. File Station checks every path against the signed-in account, so File Light shows exactly what that account may see.
- Only the rings on screen are measured; folders below one percent of the view are not opened further.
- It is read-only: it never deletes, moves or renames anything. **Open in File Station** hands that to File Station.

## Limits

- Shared folders only, as File Station sees them. System folders such as `@appdata` and snapshots are not visible without root.
- Logical file sizes as File Station reports them (kB, MB, GB, 1000-based). Btrfs snapshots and shared extents are not accounted for.
- A share inside another share (for example `home` inside `homes`) is listed but counted once in the totals.

## Privacy

No requests of its own beyond the File Station calls DSM answers, no third party, no telemetry. Sort order, column widths and the divider position are kept in the browser's local storage.

## Troubleshooting

- **File Light is missing from the main menu:** the package must be running (a stopped package hides its menu entry). Start it in Package Center.
- **The window shows an error about a DSM API:** File Station must be installed and enabled for your account.
- **Sizes differ from `df` or Storage Manager:** File Light shows file sizes in 1000-based units; Storage Manager uses 1024-based units and counts snapshots and metadata.

## Architecture Support

One noarch package for DSM 7.2 and later on every CPU.

## Getting Help

- [Package issues](https://github.com/mattcarvercom/file-light-spk/issues)
- [SynoCommunity issues](https://github.com/SynoCommunity/spksrc/issues)
