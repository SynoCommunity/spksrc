# Dark Filter

A dark theme for the DSM 7 desktop. Windows and text turn dark; pictures, icons, the wallpaper, the launcher and the taskbar keep their own colors. Each person turns it on or off for their own account in the **Dark Filter** app. **Uninstalling the package removes the theme completely.**

!!! note "Package Information"
    - **Maintainer**: @mattcarvercom
    - **Upstream**: [dark-filter-spk](https://github.com/mattcarvercom/dark-filter-spk)
    - **License**: MIT

!!! warning "Preview"
    Tested on DSM 7.4 only. DSM has no official dark mode or theming API, so a DSM update can break parts of this. If something looks wrong, turn it off in the Dark Filter app.

## Requirements

- DSM 7.2 or later
- Nothing else: there is no service and no dependency.

## Usage

After installing (leave **Run after installation** ticked) reload the DSM page. The theme is on by default. Open **Dark Filter** from the main menu to change it:

- **Dark filter:** Off, On (the default) or Follow browser, for your own account, applied at once without a reload. Follow browser goes dark or light with your browser's own dark setting (or the system's).
- **Keep original colors:** CSS selectors, one per line, whose elements keep their normal light colors.
- **Make dark:** CSS selectors, one per line, that get the theme even where it is normally left alone, for example another package's own page in a window (`iframe[src^="/my-app/"]`).
- **Custom CSS:** free CSS added after the theme, on the desktop itself.

Input is checked as you type. Errors (a selector the browser cannot parse, unbalanced braces, `@import`, HTML) disable **Apply**; a property the browser does not know is only a warning. `/* comments */` are allowed.

## How it works

- DSM starts a hidden app from this package whenever the desktop loads. It adds one style sheet to the page and does nothing else. No program runs on the NAS and nothing is fetched from anywhere.
- The style sheet inverts the page, then turns pictures, the wallpaper, the launcher, the taskbar and the widget panel back, because DSM draws those dark already or they hold real colors. Charts (canvases) are darkened with everything else, in the widget cards too, so graphs get dark backgrounds.
- DSM's own pages are themed. Other pages shown in a window (another package's page) keep their own colors unless you list them under **Make dark**.
- Settings and rules are stored per person in DSM's user settings.

## Limits

- The login page is not changed: it loads before any package code runs.
- A short flash of the light desktop can show while DSM loads.
- Anything DSM draws with colors this does not know about can look odd.

## Privacy

No network requests, no telemetry, nothing loaded from a third party. Your rules stay in your DSM user settings.

## Troubleshooting

- **Nothing is dark:** the package must be running (Package Center), and the DSM page must be reloaded once after installing.
- **A page looks wrong:** list one of its elements under **Keep original colors**, or switch the theme off for your account. Please open an issue with the app and what looks wrong.
- **Apply is disabled:** nothing changed, or a box has an error; the message under the boxes says which.

## Architecture Support

One noarch package for DSM 7.2 and later: plain files, no compiled code.

## Getting Help

- [Package issues](https://github.com/mattcarvercom/dark-filter-spk/issues)
- [SynoCommunity issues](https://github.com/SynoCommunity/spksrc/issues)
