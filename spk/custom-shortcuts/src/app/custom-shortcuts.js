// DSM builds its UI configuration (and so the main menu) once and keeps it until a package stops or starts, so after the
// management page saves a change it asks this desktop code, through postMessage, to restart this package: stop, then start.
// It lives here and not in the page because DSM may close the window while the package is stopped and the page would
// vanish halfway through; this code stays loaded and always finishes the start (and reopens the window).
// Opening the window: DSM's nginx answers 404 (route missing, for example blocked by an Access Control Profile) or 502 (service
// down) before any of this package's own code runs, and its error page says nothing useful. So the window first asks the
// package's API whether it is reachable (any answer from it counts, even "not signed in") and shows its own page if not.
window.CustomShortcutsOpenPage = function (frame, token) {
    // the window shows its text in the DSM user's language: the language code (enu, fre, ger, ...) goes along in the address
    var lang = "enu";
    try { if (/^[a-z]{3}$/.test(_S("lang"))) { lang = _S("lang"); } } catch (e) { /* keep English */ }
    var t = encodeURIComponent(token || "") + "&l=" + lang;
    function help(code) { frame.src = "/webman/3rdparty/custom-shortcuts/unavailable.html?code=" + code + "#t=" + t; }
    fetch("/custom-shortcuts/api/me", {credentials: "same-origin", cache: "no-store"}).then(function (r) {
        if (r.status === 404 || r.status >= 500) { help(r.status); } else { frame.src = "/custom-shortcuts/#t=" + t; }
    }).catch(function () { help(0); });
};

(function () {
    var PKG = "custom-shortcuts", busy = false;

    function call(method) {
        return fetch("/webapi/entry.cgi", {
            method: "POST", credentials: "same-origin",
            headers: {"X-SYNO-TOKEN": _S("SynoToken"), "Content-Type": "application/x-www-form-urlencoded"},
            body: new URLSearchParams({api: "SYNO.Core.Package.Control", method: method, version: "1", id: PKG})
        }).then(function (r) { return r.json(); }).then(function (j) {
            if (!j || j.success !== true) { throw new Error(method + " failed"); }
        });
    }
    function wait(ms) { return new Promise(function (ok) { setTimeout(ok, ms); }); }
    function start(attempt) {
        return call("start").catch(function (e) {
            if (attempt >= 3) { throw e; }
            return wait(2000).then(function () { return start(attempt + 1); });
        });
    }
    function backUp(deadline) {
        return fetch("/" + PKG + "/api/me", {credentials: "same-origin", headers: {"X-SYNO-TOKEN": _S("SynoToken")}})
            .then(function (r) { if (!r.ok) { throw new Error("not yet"); } })
            .catch(function (e) {
                if (Date.now() > deadline) { throw e; }
                return wait(1000).then(function () { return backUp(deadline); });
            });
    }
    function fromOurPage(source) {
        var frames = document.getElementsByTagName("iframe");
        for (var i = 0; i < frames.length; i++) {
            if (frames[i].contentWindow === source && (frames[i].getAttribute("src") || "").indexOf("/" + PKG + "/") === 0) { return true; }
        }
        return false;
    }

    // stop, start, wait until the package answers again; reopen the window afterwards when asked to
    function restartPackage(reopen) {
        if (busy) { return Promise.resolve(true); }   // a restart is already under way and picks up everything saved so far
        busy = true; window.CustomShortcutsBusy = true;
        return call("stop").then(function () { return start(1); }).then(function () { return backUp(Date.now() + 60000); })
            .then(function () {
                busy = false; window.CustomShortcutsBusy = false; window.CustomShortcutsPending = 0;
                window.CustomShortcutsHighlight(window.CustomShortcutsFresh); window.CustomShortcutsFresh = [];
                if (reopen && SYNO.SDS.AppLaunch) { SYNO.SDS.AppLaunch("SYNO.SDS.CustomShortcuts.Application"); }   // reopen if DSM closed it
                return true;
            })
            .catch(function () {
                busy = false; window.CustomShortcutsBusy = false;
                Ext.MessageBox.alert("Custom Shortcuts", words("restart_failed", "The package could not be restarted automatically. Start Custom Shortcuts in Package Center, then reload this page."));
                return false;
            });
    }
    window.CustomShortcutsRestart = restartPackage;
    window.CustomShortcutsPending = 0;   // how many saved changes are not in the menu yet, as last reported by the page

    window.addEventListener("message", function (ev) {
        if (ev.origin !== window.location.origin || !ev.data || !fromOurPage(ev.source)) { return; }
        if (ev.data.type === PKG + ":pending") { window.CustomShortcutsPending = Number(ev.data.pending) || 0; window.CustomShortcutsFresh = Array.isArray(ev.data.fresh) ? ev.data.fresh : []; return; }
        if (ev.data.type === PKG + ":desktop") {
            var reply = window.CustomShortcutsToDesktop(Array.isArray(ev.data.ids) ? ev.data.ids : null);
            try { ev.source.postMessage({type: PKG + ":desktopped", added: reply.added, already: reply.already, missing: reply.missing, ok: reply.ok}, window.location.origin); } catch (e) { /* page is gone */ }
            return;
        }
        if (ev.data.type !== PKG + ":apply") { return; }
        var source = ev.source;
        restartPackage(true).then(function (ok) { try { source.postMessage({type: PKG + ":applied", ok: ok}, window.location.origin); } catch (e) { /* page is gone */ } });
    });
})();

// ---- put shortcuts on the DSM desktop ----------------------------------------------------------------------------------
// The same thing "Add to desktop" in the main menu does: an entry in the user's desktop list, saved at once and read
// back to confirm it is stored. ids = the page's shortcut ids, or null for every shortcut the DSM menu has.
(function () {
    var PREFIX = "SYNO.SDS.CustomShortcuts.S";
    window.CustomShortcutsToDesktop = function (ids) {
        var res = {added: 0, already: 0, missing: 0, ok: false};
        try {
            var U = SYNO.SDS.UserSettings, D = SYNO.SDS.Desktop, known = SYNO.SDS.Config.FnMap;
            var names = ids ? ids.map(function (id) { return PREFIX + id; })
                            : Object.keys(known).filter(function (k) { return /^SYNO\.SDS\.CustomShortcuts\.S\d+$/.test(k); });
            var have = {};
            (U.getProperty("Desktop", "ShortcutItems") || []).forEach(function (i) { have[i.className] = true; });
            names.forEach(function (cn) {
                if (!known[cn]) { res.missing++; return; }               // not in the DSM menu yet (Update menu first)
                if (have[cn]) { res.already++; return; }
                D.addLaunchItem({className: cn, itemType: "desktop"}, -1);
                have[cn] = true; res.added++;
            });
            if (res.added) { D.saveState(); }                              // store now, not after the 200 ms delay
            var stored = {};
            (U.getProperty("Desktop", "ShortcutItems") || []).forEach(function (i) { stored[i.className] = true; });
            res.ok = names.every(function (cn) { return !known[cn] || stored[cn]; });
        } catch (e) { /* DSM internals changed */ }
        return res;
    };
})();

// ---- the one-time "new app" highlight --------------------------------------------------------------------------------
// After the menu was rebuilt, DSM's own one-time marker is set on the shortcuts that are new in it. These are DSM
// internals, not a documented API, so this fails quietly if they are not there.
(function () {
    var PREFIX = "SYNO.SDS.CustomShortcuts.S";
    window.CustomShortcutsHighlight = function (ids) {
        try {
            var U = SYNO.SDS.UserSettings;
            if (!ids || !ids.length || !U || !SYNO.SDS.AppUtil || typeof SYNO.SDS.AppUtil.isNewApp !== "function") { return; }
            var list = (U.getProperty("Desktop", "new_app_list") || []).slice();
            ids.forEach(function (id) { if (list.indexOf(PREFIX + id) < 0) { list.push(PREFIX + id); } });
            U.setProperty("Desktop", "new_app_list", list);
        } catch (e) { /* DSM internals changed: do nothing */ }
    };
})();

// DSM's own text mechanism (texts/<language>/strings, section [cs]); the English text given here is the fallback when a
// language has none, or when DSM's internals are not as expected.
function words(key, fallback) {
    try { var s = _T("cs", key); if (s && s !== key && String(s).indexOf("cs:") !== 0) { return s; } } catch (e) { /* use the fallback */ }
    return fallback;
}

Ext.define("SYNO.SDS.CustomShortcuts.Application", {
    extend: "SYNO.SDS.AppInstance",
    appWindowName: "SYNO.SDS.CustomShortcuts.MainWindow"
});

Ext.define("SYNO.SDS.CustomShortcuts.MainWindow", {
    extend: "SYNO.SDS.AppWindow",

    constructor: function (cfg) {
        this.appInstance = cfg.appInstance;   // DSM reads icon/app info from it during construction

        // The page talks to the package's own API, which asks DSM whether the caller is an administrator. DSM's
        // sync token travels in the URL fragment (never sent to a server, removed from the address bar by the page).
        var token = _S("SynoToken") || "";
        this.callParent([Ext.apply({
            width: 920, height: 740, minWidth: 560, minHeight: 380,
            layout: "fit",
            items: [{
                xtype: "box",
                autoEl: {tag: "iframe", src: "about:blank", frameborder: "0", style: "width:100%;height:100%;border:0"},
                listeners: {afterrender: function (box) { window.CustomShortcutsOpenPage(box.el.dom, token); }}
            }]
        }, cfg)]);

        // leaving with changes the menu does not show yet only asks "close anyway?": OK closes, Cancel stays. Updating the
        // menu is the Update menu button's job. A restart that Update menu started closes this window itself, without asking.
        this.on("beforeclose", function () {
            var n = window.CustomShortcutsPending || 0;
            if (!n || window.CustomShortcutsBusy) { return true; }
            var cat = "other";
            try { cat = new Intl.PluralRules(String(_S("lang")).slice(0, 2) === "ru" ? "ru" : "en").select(n); } catch (e) { /* English rule */ }
            var ask = words("close_" + cat, null) || words("close_other", n === 1 ? "{n} change is not in the DSM menu yet. Close anyway?" : "{n} changes are not in the DSM menu yet. Close anyway?");
            return window.confirm(ask.replace("{n}", n) + "\n\n" + words("close_hint", "The changes stay saved. Use Update menu in the status bar to apply them."));
        }, this);
    }
});
