# Package Status Widget

A widget for the DSM widget box (the panel on the right of the desktop) that tells you when a package is **stopped**. A stopped package, such as Tailscale or a backup tool, is easy to miss: Package Center shows it only when you go and look.

!!! note "Package Information"
    - **Maintainer**: @mattcarvercom
    - **Upstream**: [package-status-widget-spk](https://github.com/mattcarvercom/package-status-widget-spk)
    - **License**: MIT

## Requirements

- DSM 7.2 or later

## Usage

Add it with the **+** button in the widget box.

![Package Status Widget card](../assets/images/package-status-widget-card.png)

- **Quiet while everything runs:** "All 22 running" in green, and nothing else on the card.
- **Package updates:** when any of Package Center's sources (Synology's and the ones you added under Package Center > Settings) offers a newer version of an installed package, a blue note ("↑ 1 update", "↑ 2 updates") appears beside the headline, in the collapsed card too, like the Containers widget; the open card lists each package as a row with its installed and offered version. It is a note, not a problem: the status color does not change, and a muted or hidden package is left out. The offers are asked for every 15 minutes, not every minute.
- **When something stops:** the card turns amber ("1 stopped") or red ("1 with a problem" for a package in any other bad state) and lists only the packages that are not running, with their status.
- **Collapsed (half-height) card:** one line, such as "1 stopped: Tailscale". Minimized, the taskbar button carries the same colored dot and tooltip.
- Hover a row for its status and version; click the card to open Package Center.
- **Settings** (the gear, "Customize Widget"): a table of your packages with a **Mute** and a **Hide** column. Mute is for one you stopped on purpose: it no longer turns the card amber or red and is not counted, but is still listed, dimmed, in the open card. Hide removes the package from the widget entirely. Saved per DSM user.

![Package Status Widget settings](../assets/images/package-status-widget-settings.png)

## How it works

- The widget is a script that DSM loads with its desktop. It asks Package Center's own web API (`SYNO.Core.Package`) in your signed-in session, once a minute and only while the browser tab is visible.
- There is no service and no extra login, and nothing leaves the NAS. It only reads: it never starts, stops or changes a package.
- Settings are stored in your DSM user settings.

## Notes

DSM's widget box is not a documented API, so a DSM update could change it. The widget then shows nothing; it never breaks the desktop.

## Architecture Support

One noarch package for DSM 7.2 and later on every CPU. It contains only JavaScript.

## Getting Help

- [Package issues](https://github.com/mattcarvercom/package-status-widget-spk/issues)
- [SynoCommunity issues](https://github.com/SynoCommunity/spksrc/issues)
