// Package Status widget for the DSM desktop widget box: tells you when a package is stopped. A stopped package (Tailscale, a backup
// tool) is easy to miss, because Package Center shows it only when you go and look. The card is quiet while everything runs and
// lists only what is not running. The data comes from Package Center's own web API in the signed-in session
// (SYNO.Core.Package list, and Package.Server list for the updates, every 15 minutes), once a minute and only while the tab is visible, so there is no service and no extra login. Like Package
// Center, it is for administrators. It only reads: nothing here starts, stops or changes a package.
// DSM's widget box is not a documented API: if something in it changes, the widget shows nothing, never an error.
(function () {
    var PW = window.PackageWidget = {};
    PW.ROWS = 5;

    // ---- what a package is doing ----------------------------------------------------------------------------------------
    // "running", "stopped", or "problem" (anything else DSM reports: broken, upgrading that did not finish, ...)
    PW.classify = function (p) {
        var status = String((p && p.additional && p.additional.status) || "").toLowerCase();
        if (status === "running") { return "running"; }
        return status === "stop" || status === "stopped" ? "stopped" : "problem";
    };
    PW.LABELS = {stopped: "stopped", problem: "problem"};
    PW.label = function (p) {
        var kind = PW.classify(p), raw = String((p && p.additional && p.additional.status) || "").toLowerCase();
        return kind === "problem" ? (raw || "problem") : kind;
    };

    // Per-user choices, by package id: "muted" (stopped on purpose: never turns the card amber or red and is not counted, but is
    // still listed, quietly, in the open card) and "hidden" (never shown or counted at all).
    PW.prefs = function (raw) {
        var ids = function (a) { return Array.isArray(a) ? a.filter(function (n) { return typeof n === "string" && n; }).slice(0, 200) : []; };
        raw = raw && typeof raw === "object" ? raw : {};
        var out = {muted: ids(raw.muted), hidden: ids(raw.hidden)};
        out.muted = out.muted.filter(function (n) { return out.hidden.indexOf(n) < 0; });   // hiding wins over muting
        return out;
    };

    // "5.0.45-0" and the like: the numbers of the version, then the build after the dash. Package Center's own order; null when
    // it cannot be read, and then nothing is said about an update.
    PW.versionKey = function (v) {
        var m = /^(\d+(?:\.\d+)*)(?:-(\d+))?$/.exec(String(v || "").trim());
        return m ? m[1].split(".").map(Number).concat([-1, Number(m[2] || 0)]) : null;
    };
    PW.newer = function (offered, installed) {
        var a = PW.versionKey(offered), b = PW.versionKey(installed);
        if (!a || !b) { return false; }
        for (var i = 0; i < Math.max(a.length, b.length); i++) {
            var x = i < a.length ? a[i] : 0, y = i < b.length ? b[i] : 0;
            if (x !== y) { return x > y; }
        }
        return false;
    };
    // id -> the newest version any of Package Center's sources (Synology's and the ones added in Package Center > Settings)
    // offers; only what is newer than the installed one counts
    PW.offered = function (serverPackages) {
        var best = {};
        (serverPackages || []).forEach(function (sp) {
            if (sp && sp.id && sp.version && (!best[sp.id] || PW.newer(sp.version, best[sp.id]))) { best[sp.id] = String(sp.version); }
        });
        return best;
    };

    // Package Center's list (and what its sources offer) to what the card shows
    PW.summarize = function (packages, prefs, offered) {
        prefs = PW.prefs(prefs); offered = offered || {};
        var out = {total: 0, running: 0, stopped: 0, problems: 0, updates: 0, attention: [], updateRows: [], quiet: [], rows: [], names: []};
        (packages || []).forEach(function (p) {
            if (!p || !p.id) { return; }
            var kind = PW.classify(p), name = String(p.name || p.id);
            out.names.push({id: String(p.id), name: name});
            if (prefs.hidden.indexOf(p.id) >= 0) { return; }
            var row = {id: String(p.id), name: name, kind: kind, label: PW.label(p), version: String(p.version || "")};
            if (prefs.muted.indexOf(p.id) >= 0) { if (kind !== "running") { row.muted = true; out.quiet.push(row); } return; }
            out.total++;
            if (offered[p.id] && PW.newer(offered[p.id], p.version)) { row.update = offered[p.id]; out.updates++; }
            if (kind === "running") { out.running++; if (row.update) { out.updateRows.push(row); } return; }
            if (kind === "stopped") { out.stopped++; } else { out.problems++; }
            out.attention.push(row);   // a stopped package with an update is listed here, once, with its update noted
        });
        var rank = {problem: 0, stopped: 1};
        out.names.sort(function (a, b) { return a.name.localeCompare(b.name); });
        out.attention.sort(function (a, b) { return rank[a.kind] - rank[b.kind] || a.name.localeCompare(b.name); });
        out.quiet.sort(function (a, b) { return a.name.localeCompare(b.name); });
        out.updateRows.sort(function (a, b) { return a.name.localeCompare(b.name); });
        out.rows = out.attention.concat(out.updateRows, out.quiet).slice(0, PW.ROWS);
        out.tone = out.problems ? "bad" : (out.stopped ? "warn" : "ok");
        return out;
    };
    PW.headline = function (s) {
        if (!s.total) { return "No packages"; }
        if (!s.problems && !s.stopped) { return "All " + s.total + " running"; }
        return (s.problems ? [s.problems + " with a problem"] : []).concat(s.stopped ? [s.stopped + " stopped"] : []).join(", ");
    };
    // the collapsed (half-height) card has room for one line: the headline, and who it is about
    PW.compact = function (s) {
        if (!s.attention.length) { return PW.headline(s); }
        return PW.headline(s) + ": " + s.attention.map(function (r) { return r.name; }).join(", ");
    };
    // the blue note beside the headline, the same in the open and the collapsed card (the open card lists which ones): an update
    // is not a problem, so the status color stays as it is
    PW.updateText = function (s) { return s && s.updates ? "\u2191 " + s.updates + (s.updates === 1 ? " update" : " updates") : ""; };
    PW.detail = function (r) {
        return r.name + " - " + (r.update && r.kind === "running" ? "update available" : r.label) + (r.muted ? " (muted)" : "") +
            (r.version ? " - " + r.version : "") + (r.update ? " \u2192 " + r.update : "");
    };

    // ---- reading Package Center ------------------------------------------------------------------------------------------
    function api(name, method, version, extra) {
        var body = new URLSearchParams(Object.assign({api: name, method: method, version: version}, extra || {}));
        return fetch("/webapi/entry.cgi", {
            method: "POST", credentials: "same-origin",
            headers: {"X-SYNO-TOKEN": _S("SynoToken"), "Content-Type": "application/x-www-form-urlencoded"}, body: body
        }).then(function (r) { return r.json(); }).then(function (j) {
            if (!j || j.success !== true) { throw new Error(name + " " + method + " failed"); }
            return j.data || {};
        });
    }
    // What the sources offer is about 350 KB and changes rarely, so it is asked for every 15 minutes, not every minute; the last
    // answer is kept in between, and when a call fails the card simply shows no update rather than an error.
    PW.OFFER_EVERY = 15 * 60 * 1000;
    PW.offer = function (now) {
        if (PW.offerAt && now - PW.offerAt < PW.OFFER_EVERY) { return Promise.resolve(PW.offerCache || {}); }
        return api("SYNO.Core.Package.Server", "list", "2", {blforcereload: "false", blloadothers: "true"}).then(function (d) {
            PW.offerCache = PW.offered(d.packages); PW.offerAt = now;
            return PW.offerCache;
        }).catch(function () { return PW.offerCache || {}; });
    };
    PW.load = function (prefs) {
        return Promise.all([api("SYNO.Core.Package", "list", "1", {additional: JSON.stringify(["status"])}), PW.offer(Date.now())]).then(function (got) {
            return PW.summarize(got[0].packages, prefs, got[1]);
        });
    };

    // ---- drawing --------------------------------------------------------------------------------------------------------
    var TONES = {
        bad: {bg: "rgba(229,72,77,.14)", fg: "#b42318", dot: "#e5484d"},
        warn: {bg: "rgba(240,173,46,.18)", fg: "#8a5a00", dot: "#f0ad2e"},
        ok: {bg: "rgba(58,197,105,.14)", fg: "#1d7a45", dot: "#3ac569"}
    };
    PW.TONES = TONES;
    var UPDATE = "#2f7de1";
    function esc(t) { return String(t).replace(/[&<>"']/g, function (ch) { return {"&": "&amp;", "<": "&lt;", ">": "&gt;", "\"": "&quot;", "'": "&#39;"}[ch]; }); }
    var ROW = "display:flex;align-items:center;gap:8px;height:22px;font-size:12px;white-space:nowrap;";
    var GEAR = "<span data-act=\"settings\" ext:qtip=\"Customize Widget\" style=\"flex:none;margin-left:auto;padding:0 2px;font-size:15px;opacity:.7;cursor:pointer;\">&#9881;</span>";
    var OPEN = " ext:qtip=\"Open Package Center\"";
    PW.render = function (s, compact, error) {
        var head = "display:flex;align-items:center;gap:8px;height:28px;padding:0 10px;border-radius:6px;font-size:13px;cursor:pointer;";
        if (error) { return "<div style=\"" + head + "background:rgba(128,128,128,.14);\"" + OPEN + ">" + esc(error) + "</div>"; }
        if (!s) { return "<div style=\"" + head + "cursor:default;\"></div>"; }
        var t = TONES[s.tone];
        var text = compact ? PW.compact(s) : PW.headline(s), up = PW.updateText(s);
        var html = "<div style=\"" + head + "background:" + t.bg + ";color:" + t.fg + ";\">" +
            "<span" + OPEN + " style=\"flex:none;width:9px;height:9px;border-radius:50%;background:" + t.dot + ";\"></span>" +
            "<b" + OPEN + " style=\"min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;\">" + esc(text) + "</b>" +
            (up ? "<span ext:qtip=\"Package updates available in Package Center\" style=\"flex:none;color:" + UPDATE + ";font-weight:bold;\">" + esc(up) + "</span>" : "") + GEAR + "</div>";
        if (compact) { return html; }
        if (!s.rows.length && !s.updates) {
            return html + "<div style=\"margin-top:14px;text-align:center;font-size:12px;opacity:.6;\">Nothing is stopped.</div>";
        }
        return html + "<div style=\"margin-top:6px;\">" + s.rows.map(function (r) {
            var rt = r.kind === "problem" ? TONES.bad : (r.kind === "running" ? TONES.ok : TONES.warn);
            var arrow = r.update ? "<span style=\"flex:none;color:" + UPDATE + ";font-weight:bold;\">&#8593;</span>" : "";
            var tail = r.kind === "running" ? "<span style=\"flex:none;color:" + UPDATE + ";\">" + esc(r.version + " \u2192 " + r.update) + "</span>"
                : "<span style=\"flex:none;color:" + (r.muted ? "inherit" : rt.fg) + ";\">" + esc(r.muted ? r.label + ", muted" : r.label) + "</span>";
            return "<div ext:qtip=\"" + esc(PW.detail(r)) + "\" style=\"" + ROW + (r.muted ? "opacity:.55;" : "") + "\">" +
                "<span style=\"flex:none;width:7px;height:7px;border-radius:50%;background:" + (r.muted ? "#8a8a8a" : rt.dot) + ";\"></span>" + arrow +
                "<span style=\"flex:1;min-width:0;overflow:hidden;text-overflow:ellipsis;\">" + esc(r.name) + "</span>" + tail + "</div>";
        }).join("") + "</div>";
    };

    // ---- the settings dialog body ---------------------------------------------------------------------------------------
    var DLG_CSS = ".pw-dlg{--pw-accent:#4f8cff;padding:14px 16px 16px;font-size:12.5px;line-height:1.35}" +
        ".pw-dlg .pw-sec{background:rgba(128,128,128,.1);border:1px solid rgba(128,128,128,.22);border-radius:10px;padding:10px 12px}" +
        ".pw-dlg .pw-note{margin:0 0 8px;opacity:.7;font-size:11.5px}" +
        ".pw-dlg .pw-list{max-height:360px;overflow:auto;border-radius:6px}" +
        ".pw-dlg table{border-collapse:collapse;width:100%;table-layout:fixed}" +
        ".pw-dlg th{position:sticky;top:0;z-index:1;background:var(--pw-bg,#2b2b2b);text-align:center;padding:6px 4px;font-weight:600;border-bottom:2px solid rgba(128,128,128,.5)}" +
        ".pw-dlg th:first-child,.pw-dlg td:first-child{text-align:left;padding-left:6px}" +
        ".pw-dlg td{padding:5px 4px;text-align:center;border-bottom:1px solid rgba(128,128,128,.2);overflow:hidden;text-overflow:ellipsis;white-space:nowrap}" +
        ".pw-dlg tbody tr:hover{background:rgba(128,150,255,.12)}" +
        ".pw-dlg td input[type=checkbox]{width:15px;height:15px;margin:0;accent-color:var(--pw-accent);cursor:pointer}";
    PW.settingsHtml = function (names, prefs) {
        prefs = PW.prefs(prefs);
        var box = function (kind, id, on) { return "<td><input type=\"checkbox\" data-" + kind + "=\"" + esc(id) + "\"" + (on ? " checked" : "") + "></td>"; };
        var rows = (names || []).map(function (n) {
            return "<tr><td title=\"" + esc(n.name) + "\">" + esc(n.name) + "</td>" + box("mute", n.id, prefs.muted.indexOf(n.id) >= 0) + box("hide", n.id, prefs.hidden.indexOf(n.id) >= 0) + "</tr>";
        }).join("");
        return "<div class=\"pw-dlg\"><style>" + DLG_CSS + "</style><div class=\"pw-sec\">" +
            "<p class=\"pw-note\">The card lists only packages that are not running.</p><div class=\"pw-list\"><table><colgroup><col><col style=\"width:60px\"><col style=\"width:60px\"></colgroup>" +
            "<thead><tr><th>Package</th><th title=\"Mute: stopped on purpose. It no longer turns the card amber or red and is not counted, but is still listed, dimmed, in the open card.\">Mute</th>" +
            "<th title=\"Hide: never shown on the card and not counted.\">Hide</th></tr></thead><tbody>" + rows + "</tbody></table></div></div></div>";
    };
    // what the dialog's boxes say, as prefs (hiding unmutes)
    PW.readSettings = function (root) {
        var q = function (sel) { return Array.prototype.slice.call(root.querySelectorAll(sel)); };
        return PW.prefs({
            muted: q("input[data-mute]:checked").map(function (e) { return e.getAttribute("data-mute"); }),
            hidden: q("input[data-hide]:checked").map(function (e) { return e.getAttribute("data-hide"); })
        });
    };
})();

// ---- the card in DSM's widget box -------------------------------------------------------------------------------------
// The host (DSM's Widgets/MainVue.js) renders a 318 px card: 172 px high expanded, 84 px collapsed (it calls doExpand and
// doCollapse), and calls onActivate/onDeactivate, though not reliably, so rendering also starts the polling (idempotent).
if (typeof Ext !== "undefined" && Ext.define) {
    Ext.define("SYNO.SDS.PackageWidget.Widget", {
        extend: "Ext.Panel",
        minimizable: true,
        WIDTH: 296, HEIGHT: 172, COMPACT: 84, POLL: 60000,

        constructor: function (config) {
            this.timer = null; this.summary = null; this.error = ""; this.compact = false;
            this.callParent([Ext.apply({
                layout: "fit", border: false, defaults: {border: false},
                items: [{
                    itemId: "body", width: this.WIDTH, height: this.HEIGHT, border: false,
                    bodyStyle: "padding:6px 11px 8px 11px;font-family:Helvetica,Arial,sans-serif;background:transparent;",
                    html: window.PackageWidget.render(null, false)
                }],
                listeners: {scope: this, render: {fn: this.onWidgetRender, single: true}}
            }, config)]);
            // the taskbar button for the minimized card; without the class the card could not be brought back
            if (SYNO.SDS.PackageWidget.MiniWidget) { this.toggleButtonCls = SYNO.SDS.PackageWidget.MiniWidget; } else { this.minimizable = false; }
        },

        // NOT named onRender: that is an Ext.Component template method, and replacing it leaves the panel without an element
        onWidgetRender: function () {
            var el = this.body || this.getEl();
            if (el) {
                el.on("click", function (e) {
                    if (e.getTarget("[data-act=settings]")) { this.openSettings(); }
                    else { SYNO.SDS.AppLaunch("SYNO.SDS.PkgManApp.Instance"); }
                }, this);
            }
            this.start();
        },
        start: function () {
            var self = this;
            if (this.timer) { return; }
            var tick = function () { if (!self.isDestroyed && !document.hidden) { self.refresh(); } };
            tick(); this.timer = setInterval(tick, this.POLL);
            // refresh at once when the tab is looked at again, instead of showing what was last fetched
            this.onVisible = function () { if (self.timer && !self.isDestroyed && !document.hidden) { self.refresh(); } };
            document.addEventListener("visibilitychange", this.onVisible, false);
        },
        stop: function () {
            if (this.timer) { clearInterval(this.timer); this.timer = null; }
            if (this.onVisible) { document.removeEventListener("visibilitychange", this.onVisible, false); this.onVisible = null; }
        },
        refresh: function () {
            var self = this;
            window.PackageWidget.load(this.getPrefs()).then(function (s) { self.summary = s; self.error = ""; self.paint(); }, function () {
                self.summary = null; self.error = "Package Center is not available"; self.paint();
            });
        },
        // the person's choices, kept in their DSM user settings (so they follow them to every browser)
        getPrefs: function () {
            try { return window.PackageWidget.prefs(SYNO.SDS.UserSettings.getProperty("PackageWidget", "prefs")); }
            catch (e) { return window.PackageWidget.prefs(null); }
        },
        savePrefs: function (prefs) {
            try { SYNO.SDS.UserSettings.setProperty("PackageWidget", "prefs", prefs); } catch (e) { /* not saved this time */ }
            this.refresh();
        },
        openSettings: function () {
            var self = this, PW = window.PackageWidget;
            if (this.dialog && !this.dialog.isDestroyed) { this.dialog.toFront(); return; }
            this.dialog = new (SYNO.SDS.ModalWindow || Ext.Window)({
                title: "Packages Widget", width: 400, closable: true, resizable: false, constrain: true, autoHeight: true,
                html: PW.settingsHtml((this.summary && this.summary.names) || [], this.getPrefs()),
                listeners: {afterrender: function (w) {
                    var root = w.body.dom, bg = "";
                    for (var el = root; el && !bg; el = el.parentElement) { var c = getComputedStyle(el).backgroundColor; if (c && c !== "transparent" && !/rgba\(.*,\s*0\)$/.test(c)) { bg = c; } }
                    if (bg) { root.firstChild.style.setProperty("--pw-bg", bg); }   // the sticky header must hide what scrolls under it
                    root.addEventListener("change", function (e) {
                        var t = e.target;
                        if (t && t.getAttribute && t.getAttribute("data-hide") && t.checked) {   // hiding wins over muting
                            Array.prototype.forEach.call(root.querySelectorAll("input[data-mute]"), function (x) { if (x.getAttribute("data-mute") === t.getAttribute("data-hide")) { x.checked = false; } });
                        }
                        self.savePrefs(PW.readSettings(root));
                    });
                }}
            });
            this.dialog.show();
        },
        paint: function () {
            var body = this.getComponent("body"), PW = window.PackageWidget;
            if (this.isDestroyed || !body || !body.body) { return; }
            body.body.update(PW.render(this.summary, this.compact, this.error));
            if (this.taskButton && this.taskButton.setStatus) { this.taskButton.setStatus(this.summary); }
        },
        doCollapse: function () { this.compact = true; this.getEl().setHeight(this.COMPACT); this.doLayout(); this.paint(); },
        doExpand: function () { this.compact = false; this.getEl().setHeight(this.HEIGHT); this.doLayout(); this.paint(); },
        onActivate: function () { this.start(); },
        onDeactivate: function () { this.stop(); },
        mask: Ext.emptyFn,
        unmask: Ext.emptyFn,
        destroy: function () {
            this.stop();
            if (this.dialog && !this.dialog.isDestroyed) { this.dialog.destroy(); }
            if (this.taskButton) { Ext.destroy(this.taskButton); }
            SYNO.SDS.PackageWidget.Widget.superclass.destroy.call(this);
        }
    });

    // The minimized card's button on the taskbar: the package icon with a dot in the status color, and the headline as its tooltip.
    // This is where a stopped package is noticed while the card is out of the way.
    if (SYNO.SDS && SYNO.SDS._SystemTray && SYNO.SDS._SystemTray.Component) {
        Ext.define("SYNO.SDS.PackageWidget.MiniWidget", {
            extend: "SYNO.SDS._SystemTray.Component",
            ICON: "/webman/3rdparty/package-status-widget/images/package-status-widget-64.png",
            constructor: function (config) { Ext.apply(config, {width: 32, height: 32}); this.callParent(arguments); },
            afterRender: function () {
                this.callParent(arguments);
                var panel = this.instance && this.instance.panel;
                this.setStatus(panel ? panel.summary : null);
            },
            setStatus: function (s) {
                if (this.isDestroyed || !this.rendered) { return; }
                var PW = window.PackageWidget, tip = "Packages", dot = "";
                if (s) {
                    tip += " - " + PW.compact(s) + (s.updates ? ", " + s.updates + (s.updates === 1 ? " update" : " updates") + " available" : "");
                    dot = "<span style=\"position:absolute;right:2px;bottom:3px;width:9px;height:9px;border-radius:50%;background:" + PW.TONES[s.tone].dot +
                        ";box-shadow:0 0 0 1.5px rgba(0,0,0,.4);\"></span>";
                }
                this.update("<div style=\"position:relative;width:32px;height:32px;cursor:pointer;background:url(" + this.ICON + ") center / 28px no-repeat;\">" + dot + "</div>");
                this.getEl().set({"ext:qtip": Ext.util.Format.htmlEncode(tip)});
            }
        });
    }
}
