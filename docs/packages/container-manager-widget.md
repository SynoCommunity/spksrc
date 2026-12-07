# Container Manager Widget

A widget for the DSM widget box (the panel on the right of the desktop) that shows your containers at a glance, which DSM's Container Manager does not provide on the desktop: how many run, which ones need attention, and what the busiest ones use.

!!! note "Package Information"
    - **Maintainer**: @mattcarvercom
    - **Upstream**: [container-manager-widget-spk](https://github.com/mattcarvercom/container-manager-widget-spk)
    - **License**: MIT

## Requirements

- DSM 7.2 or later
- Container Manager (the widget reads its web API, so it is for administrators, like Container Manager itself)

## Usage

Add it with the **+** button in the widget box.

![Container Manager Widget card](../assets/images/container-manager-widget-card.png)

- **Headline:** "All 19 running", "2 containers need attention" or "17 running, 2 stopped", with a color dot.
- **Attention first:** crashed, restarting, unhealthy, paused and stopped containers are listed before anything else.
- **Busiest containers:** the rest of the card lists the containers using the most CPU (or memory, by name, or uptime), in either direction, with their CPU and memory.
- **Image updates:** when Container Manager says an image has an update available, a blue arrow note ("↑ 1 update") appears beside the headline and a blue arrow marks the running containers that use it, listed ahead of the busiest. It is the same flag Container Manager's Image page shows, counted once per image, and the status color does not change. Muted and hidden containers are left out. The flag is Container Manager's, which refreshes it once a day: an image you update outside Container Manager (WUD, `docker compose pull`) can keep showing an update until its next check.
- **Unused images:** a gray note ("3 unused · 1.2 GB") counts the images no container uses, running or not, muted or hidden or not, and shows the most their removal could free. Images share layers, so the real figure is lower. It is a note, not a problem. Remove them on Container Manager's Image page.
- **CPU graph and watermarks:** each running container has a graph beside its CPU (the last five minutes). CPU and memory figures turn amber and then red past watermarks you set (CPU in percent of the NAS, memory in MB), and a container past red is listed and counted as "high usage" even though it runs fine.
- **Hover a row** for its uptime. Click the card to open Container Manager.
- **Collapsed (small) view:** the headline only. Minimized, the taskbar button carries the same color dot and tooltip.
- **Settings** (the gear, "Customize Widget"): sort by CPU, Memory, Name or Uptime (click the active one to flip the direction); a two-handle slider per watermark, or typed figures, with a Reset; and per container **Pin** (always listed first, up to five), **Mute** (never raises an alert and is not counted, for one you stopped on purpose, but is still listed by usage while it runs) and **Hide** (never shown or counted). Saved per DSM user.

![Container Manager Widget settings](../assets/images/container-manager-widget-settings.png)

## How it works

- The widget is a script that DSM loads with its desktop. It asks Container Manager's own web API (`SYNO.Docker.Container`) in your signed-in session, every 10 seconds and only while the browser tab is visible.
- There is no service, no extra login and no network traffic of its own; nothing leaves the NAS. It only reads: it never starts, stops or changes a container.
- Settings are stored in your DSM user settings.

## Notes

DSM's widget box is not a documented API, so a DSM update could change it. The widget then shows nothing; it never breaks the desktop.

## Architecture Support

One noarch package for DSM 7.2 and later on every CPU. It contains only JavaScript.

## Getting Help

- [Package issues](https://github.com/mattcarvercom/container-manager-widget-spk/issues)
- [SynoCommunity issues](https://github.com/SynoCommunity/spksrc/issues)
