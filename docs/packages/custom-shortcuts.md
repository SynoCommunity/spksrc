# Custom Shortcuts

Add your own shortcuts to the DSM main menu: a link to your router, a self-hosted app, a dashboard, anything with a web address. A management window lets DSM administrators add, edit and remove shortcuts and give each one an icon. **Uninstalling the package removes every shortcut it created.**

!!! note "Package Information"
    - **Maintainer**: @mattcarvercom
    - **Upstream**: [custom-shortcuts-spk](https://github.com/mattcarvercom/custom-shortcuts-spk)
    - **License**: MIT

## Requirements

- DSM 7.2 or later
- **Node.js v22** (Synology package, 22.13 or newer), installed automatically as a dependency when Package Center can find it

## Usage

Open **Custom Shortcuts** from the DSM main menu (administrators only).

![Custom Shortcuts management window](../assets/images/custom-shortcuts-window.png)

- **Add shortcut:** a title, an address (`http://` or `https://`), who can see it (administrators only, or everyone), an icon and an optional comment (a note for yourself, shown only in the list). Choose an image (any size; it is resized in your browser) or a colored letter tile. Every field has a **?** help hover, and fields are checked as you type: Save stays disabled until everything is valid.
- **Count and filter:** the list shows how many shortcuts you have and a live filter over title, address and comment.
- **Edit / Delete:** change or remove a shortcut at any time.
- **Selected rows:** tick one or more rows (the box at the top selects all) and use, in this order, Show, Hide, Send to desktop, Delete (it asks first) or Export next to the selected count. A hidden shortcut stays in the list, dimmed and marked Hidden, but is not in the DSM menu.
- **Clone** copies a shortcut; **Fetch title, comment and icon** in the form suggests values from the page (only when you click it); **Import > From Docker containers** shows the containers in Container Manager as a table, one row per container: its icon, title, address and published ports (NAS port → container port). The address is a DSM reverse proxy rule that leads to one of its ports; without one, it is this NAS and a port that answers with a web page, and the address list holds the other choices. When the list opens, each page is read (a few at a time) for its icon, title and comment, and each port a rule does not cover is tested for a web page. Services without a web page, and containers without a port, are muted and hidden unless you tick *Show containers that did not answer with a web page*; containers that already have a shortcut (by container name or by address) are hidden unless you ask. The header box selects every row, and the button shows how many are ticked. **Import > From DSM reverse proxy** lists the rules from Control Panel > Login Portal > Advanced > Reverse Proxy and adds the ones you pick.
- **Export / Import:** tick the shortcuts you want and use the Export menu next to the selected count: as is, or without host names. One shortcut works too. The file is versioned JSON with the icons included and loads on another NAS. Import previews what would change and can add, update matching or replace all. The format is documented and has a JSON Schema in the upstream repository.
- **Settings** (the gear): a global switch for the menu and a `*` marker in menu titles.

Changes are saved at once but reach the DSM menu when you press **Update menu** (or when you close the window and agree); that restarts the package for a few seconds, because DSM only rebuilds its menu then. Drag icons in the main menu to reorder them, or drag one to the desktop to pin it there; both are DSM features and are remembered per user. **Add all to desktop** (or **To desktop** for the selected shortcuts) does the pinning for many at once, skipping the ones already on your desktop. Clicking a shortcut opens its address in a new browser tab. Note that DSM's own hover text for a menu entry reads "[Running]"; that comes from DSM and does not describe the target website.

## How it works

- A small service (Synology's Node.js, running as the package user) keeps the list in a SQLite database and writes DSM's application config and icon files from it. DSM picks the change up on the next page load.
- The management window talks to that service through DSM's own web server (`web-config` / `app-portal`), so nothing new listens on the network.
- Every request is checked against DSM: the browser's session and sync token must belong to an administrator, otherwise nothing is read or changed.
- DSM builds its UI configuration once and keeps it until a package stops or starts, so after a change the management page asks the DSM desktop (postMessage) to restart this package, which refreshes the main-menu entries (the window is reopened if DSM closes it). DSM also only shows a menu entry once a privilege rule allows it, so when an administrator saves a shortcut the service asks DSM (`SYNO.Core.AppPriv.Rule`, sending only the rules that differ so Log Center stays quiet) to allow it for the administrators group or for everyone, using that administrator's own session. The service holds no credentials of its own and never runs as root. Deleting a shortcut removes its rule.
- Text fields reject control, invisible and direction-changing characters and `<` `>`; addresses must be plain `http(s)` URLs without embedded credentials. The browser and the service apply the same rules (one shared file).

## Data

```
/var/packages/custom-shortcuts/var/shortcuts.db
```

The shortcuts live in the database and survive package upgrades. DSM's uninstall dialog asks whether to keep your data (the default) or erase it (red option). Keeping it means reinstalling brings the shortcuts back; erasing removes `/volume1/@appdata/custom-shortcuts`. Either way the menu entries go. DSM 7 does not let a package remove the privilege rules it added in DSM (they are harmless without the shortcuts), so the first time an administrator opens Custom Shortcuts after the next install the package restores the rules it needs and removes the leftovers.

## Privacy

The package makes outbound requests only when you ask, to addresses you typed or that your own reverse proxy rules list: *Fetch from address* and the optional icon read during a reverse proxy import (a few small requests per address). It sends nothing to any third party and has no telemetry.

## Troubleshooting

- **"Sorry, the page you are looking for is not found" when opening Custom Shortcuts:** if you use an Access Control Profile for DSM, open Control Panel > Login Portal > Applications, select Custom Shortcuts, click Edit and choose the same profile under *Access Control Profile*. A newly installed application has none. The window shows these steps itself, with a button that opens that settings page. Without a profile this is not the cause.
- **Shortcuts are missing from the menu:** the package must be running (a stopped package hides its menu entries). Start it in Package Center, then check the menu.
- **"Only DSM administrators can manage shortcuts":** sign in with an administrator account.
- **"Node.js v22 required" in the log:** install or update the Node.js v22 package from Package Center.

## Architecture Support

One noarch package for DSM 7.2 and later on every CPU that Synology's Node.js v22 package supports (x86_64, aarch64, armv7).

## Getting Help

- [Package issues](https://github.com/mattcarvercom/custom-shortcuts-spk/issues)
- [SynoCommunity issues](https://github.com/SynoCommunity/spksrc/issues)
