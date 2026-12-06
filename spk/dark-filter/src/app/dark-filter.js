// Dark Filter for the DSM desktop. DSM starts the hidden app SYNO.SDS.DarkFilter.Agent in every session when the desktop loads
// (see the app config), and that adds dark.css to the page. The "Dark Filter" app is only a switch for the person's own account.
// DSM's desktop is not a documented API, so everything here fails quietly: with the style sheet missing or DSM changed, the
// desktop simply stays light.
(function () {
    var PKG = "dark-filter", BASE = "/webman/3rdparty/" + PKG + "/", ID = "dark-filter";
    var dm = window.DsmDarkFilter = {on: false, started: false};

    function quiet(fn) { try { return fn(); } catch (e) { return undefined; } }
    function link(doc, file) {
        var l = doc.createElement("link");
        l.id = ID; l.rel = "stylesheet"; l.href = BASE + file;
        (doc.head || doc.documentElement).appendChild(l);
    }
    function addTo(doc, file) { if (doc && !doc.getElementById(ID)) { link(doc, file); } }
    function removeFrom(doc) { var l = doc && doc.getElementById(ID); if (l) { l.parentNode.removeChild(l); } }

    // pages of their own inside windows (same origin): the picture fix-up only, see dark-frame.css
    function eachFrame(fn) {
        var frames = document.getElementsByTagName("iframe");
        for (var i = 0; i < frames.length; i++) { quiet(function () { var d = frames[i].contentDocument; if (d && d.location.origin === location.origin) { fn(d, frames[i]); } }); }
    }
    // Only pages that are DSM's own (served from /webman/) are themed. Other pages in a window, such as a package's own
    // page, are left as their authors made them: dark.css switches the inversion off for them.
    function isDsmFrame(frame) { var s = frame.getAttribute("src") || ""; return s.indexOf("/webman/") === 0 || /^https:\/\/[a-z.]*synology\.com\//i.test(s); }
    dm.isDsmFrame = isDsmFrame;
    function frameLoaded(frame) {
        if (!dm.on || !themed(frame)) { return; }
        quiet(function () { var d = frame.contentDocument; if (d && d.location.origin === location.origin) { addTo(d, "dark-frame.css"); } });
    }
    function watchFrames() {
        if (dm.observer || !window.MutationObserver) { return; }
        dm.observer = new MutationObserver(function (list) {
            list.forEach(function (m) {
                for (var i = 0; i < m.addedNodes.length; i++) {
                    var n = m.addedNodes[i];
                    if (n.nodeType !== 1) { continue; }
                    var frames = n.tagName === "IFRAME" ? [n] : n.getElementsByTagName ? n.getElementsByTagName("iframe") : [];
                    for (var j = 0; j < frames.length; j++) {
                        (function (f) { f.addEventListener("load", function () { frameLoaded(f); }); frameLoaded(f); })(frames[j]);
                    }
                }
            });
        });
        dm.observer.observe(document.body, {childList: true, subtree: true});
    }

    // ---- the person's own rules -----------------------------------------------------------------------------------------
    // "keep": CSS selectors whose elements keep their normal (light) colors, one per line. "css": free CSS added after the
    // theme. Both are stored in the person's own DSM user settings and only ever applied to that person's own desktop.
    var LIMITS = {rules: 50, selector: 200, css: 20000};
    var KEEP = "filter: invert(1) hue-rotate(180deg)";
    // selector lines to {selectors: [...], errors: [...]}; anything that could end the rule or start another is refused
    // /* comments */ are allowed in both boxes; they are blanked out but keep their line breaks so line numbers stay right
    function noComments(text) { return String(text || "").replace(/\/\*[\s\S]*?\*\//g, function (m) { return m.replace(/[^\n]/g, ""); }); }
    // split on commas that are not inside (...), [...] or quotes, so :is(a, b) stays one selector
    function splitTop(line) {
        var parts = [], depth = 0, q = "", cur = "";
        for (var i = 0; i < line.length; i++) {
            var ch = line.charAt(i);
            if (q) { if (ch === "\\") { cur += ch + line.charAt(++i); continue; } if (ch === q) { q = ""; } }
            else if (ch === "\"" || ch === "'") { q = ch; }
            else if (ch === "(" || ch === "[") { depth++; }
            else if (ch === ")" || ch === "]") { depth = Math.max(0, depth - 1); }
            else if (ch === "," && !depth) { parts.push(cur); cur = ""; continue; }
            cur += ch;
        }
        parts.push(cur); return parts;
    }
    // One selector per line (commas also work). A trailing empty { } is accepted, so ".a > .b { }" can be pasted as it is.
    dm.parseKeep = function (text, label) {
        var out = {selectors: [], errors: []};
        if (/\/\*/.test(noComments(text))) { out.errors.push("A comment is not closed: add */ at its end."); return out; }
        noComments(text).split(/\n/).forEach(function (line, i) {
            var where = (label ? label + ", line " : "Line ") + (i + 1) + ": ";
            line = line.replace(/\{\s*\}\s*$/, "");
            if (/[{}]/.test(line)) { out.errors.push(where + "this box takes selectors only. Put declarations in Custom CSS."); return; }
            splitTop(line).forEach(function (part) {
                var s = part.trim();
                if (!s) { return; }
                if (s.length > LIMITS.selector) { out.errors.push(where + "too long."); }
                else if (/[;<]/.test(s) || s.charAt(0) === "@") { out.errors.push(where + "\"" + s.slice(0, 40) + "\" is not a selector."); }
                else if (out.selectors.length >= LIMITS.rules) { out.errors.push("At most " + LIMITS.rules + " selectors."); }
                else { out.selectors.push(s); }
            });
        });
        return out;
    };
    // "dark": selectors that get the theme even where it leaves them alone (the theme's own put-back is switched off for them)
    dm.rulesCss = function (keepText, css, darkText) {
        var keep = dm.parseKeep(keepText), parts = keep.selectors.map(function (s) {
            return s + " {" + KEEP + "}\n" + s + " img, " + s + " video, " + s + " canvas {filter: none}";
        });
        dm.parseKeep(darkText, "Make dark").selectors.forEach(function (s) { parts.push(s + " {filter: none !important}"); });
        if (css && String(css).trim()) { parts.push(String(css).slice(0, LIMITS.css)); }
        return parts.join("\n");
    };
    // Gentle checks to nudge toward proper use. Errors stop Apply; warnings only say what the browser will probably ignore.
    dm.check = function (keepText, css, darkText) {
        var out = {errors: [], warnings: []};
        [dm.parseKeep(keepText), dm.parseKeep(darkText, "Make dark")].forEach(function (list) {
            list.errors.forEach(function (e) { out.errors.push(e); });
            list.selectors.forEach(function (s) {
                try { if (document.querySelector) { document.querySelector(s); } } catch (e) { out.errors.push("\"" + s + "\" is not a valid selector."); }
            });
        });
        css = String(css || "");
        if (/\/\*/.test(noComments(css))) { out.errors.push("A comment is not closed: add */ at its end."); }
        if (css.length > LIMITS.css) { out.errors.push("Custom CSS is too long."); }
        if (/@import|<\/?style|<script/i.test(css)) { out.errors.push("Custom CSS cannot use @import or contain HTML."); }
        if (css.split("{").length !== css.split("}").length) { out.errors.push("Custom CSS has unbalanced { }."); }
        if (!out.errors.length && noComments(css).trim()) {
            try {
                var st = document.createElement("style"); st.textContent = css; (document.head || document.documentElement).appendChild(st);
                var rules = st.sheet ? Array.prototype.slice.call(st.sheet.cssRules) : null;
                if (rules) {
                    if (!rules.length) { out.warnings.push("No rule in the custom CSS was understood."); }
                    var written = (css.replace(/\/\*[\s\S]*?\*\//g, "").match(/[^{};]+:[^{};]+(?=[;}])/g) || []).length, kept = 0;
                    rules.forEach(function (r) { kept += r.style ? r.style.length : 0; });
                    if (written > kept) { out.warnings.push("The browser ignored some declarations (a property or value it does not know)."); }
                }
                st.parentNode.removeChild(st);
            } catch (e) { /* cannot check here: no warning */ }
        }
        return out;
    };
    function setCustom(doc, css) {
        var s = doc.getElementById(ID + "-custom");
        if (!css) { if (s) { s.parentNode.removeChild(s); } return; }
        if (!s) { s = doc.createElement("style"); s.id = ID + "-custom"; (doc.head || doc.documentElement).appendChild(s); }
        s.textContent = css;
    }

    function get(key, fallback) { var v = quiet(function () { return SYNO.SDS.UserSettings.getProperty("DarkFilter", key); }); return v === undefined || v === null ? fallback : v; }
    // mode: "on" (always dark, the default), "off", or "auto" (follow the browser). 0.1.0 saved only an on/off switch ("enabled").
    var MODES = ["off", "on", "auto"];
    function savedMode() { var m = get("mode", ""); return MODES.indexOf(m) >= 0 ? m : (get("enabled", true) === false ? "off" : "on"); }
    dm.settings = function () { return {mode: savedMode(), keep: String(get("keep", "")), dark: String(get("dark", "")), css: String(get("css", ""))}; };
    dm.store = function (key, value) { quiet(function () { SYNO.SDS.UserSettings.setProperty("DarkFilter", key, value); }); };

    // pages in windows that are themed: DSM's own, and any the person listed under "Make dark"
    var forcedList = "";
    function themed(frame) { return isDsmFrame(frame) || (forcedList !== "" && quiet(function () { return frame.matches(forcedList); }) === true); }
    function syncFrames() { eachFrame(function (d, f) { if (themed(f)) { addTo(d, "dark-frame.css"); } else { removeFrom(d); } }); }
    function useRules(s) { forcedList = dm.parseKeep(s.dark, "Make dark").selectors.join(","); setCustom(document, dm.rulesCss(s.keep, s.css, s.dark)); syncFrames(); }
    dm.changed = [];   // called after every apply, so an open settings window can show the state
    dm.apply = function (on) {
        dm.on = !!on;
        if (dm.on) {
            addTo(document, "dark.css"); watchFrames(); useRules(dm.settings());
        } else { removeFrom(document); setCustom(document, ""); eachFrame(function (d) { removeFrom(d); }); }
        dm.changed.forEach(function (fn) { quiet(fn); });
    };
    // "auto": the browser's own dark setting (prefers-color-scheme) decides, and the desktop changes at once when the browser or
    // the system switches. A browser without matchMedia gets the default, dark.
    function media() { return quiet(function () { return window.matchMedia("(prefers-color-scheme: dark)"); }); }
    dm.browserDark = function () { var m = media(); return m ? !!m.matches : true; };
    dm.wanted = function () { var mode = dm.settings().mode; return mode === "auto" ? dm.browserDark() : mode === "on"; };
    dm.saveMode = function (mode) { if (MODES.indexOf(mode) < 0) { return false; } dm.store("mode", mode); dm.apply(dm.wanted()); return true; };
    function watchBrowser() {
        var m = media(), handler = function () { if (dm.settings().mode === "auto") { dm.apply(dm.wanted()); } };
        if (!m) { return; }
        if (m.addEventListener) { m.addEventListener("change", handler); } else if (m.addListener) { m.addListener(handler); }
    }
    dm.saveRules = function (keepText, css, darkText) { if (dm.check(keepText, css, darkText).errors.length) { return false; } dm.store("keep", String(keepText || "")); dm.store("dark", String(darkText || "")); dm.store("css", String(css || "")); if (dm.on) { useRules({keep: keepText, css: css, dark: darkText}); } return true; };
    dm.start = function () { if (!dm.started) { dm.started = true; watchBrowser(); dm.apply(dm.wanted()); } };
})();

Ext.define("SYNO.SDS.DarkFilter.Agent", {
    extend: "SYNO.SDS.AppInstance",
    initInstance: function () {
        this.addInstance(new Ext.Component({appInstance: this}));   // no window: DSM only needs an instance to keep alive
        window.DsmDarkFilter.start();
    }
});

Ext.define("SYNO.SDS.DarkFilter.Application", {
    extend: "SYNO.SDS.AppInstance",
    appWindowName: "SYNO.SDS.DarkFilter.MainWindow"
});

Ext.define("SYNO.SDS.DarkFilter.MainWindow", {
    extend: "SYNO.SDS.AppWindow",

    constructor: function (cfg) {
        this.appInstance = cfg.appInstance;   // DSM reads icon/app info from it during construction
        var box = "width:100%;box-sizing:border-box;border:1px solid rgba(128,128,128,.5);border-radius:6px;padding:8px;font:13px/1.4 monospace;background:transparent;color:inherit;resize:vertical";
        // Off / On / Follow browser: three radio buttons drawn as one segmented control with CSS alone: no icon font, no image,
        // nothing fetched from anywhere
        var seg = function (v, label) { return '<label><input type="radio" name="dm-mode" value="' + v + '"><span>' + label + '</span></label>'; };
        var sw = '<style>.dm-seg{display:inline-flex;margin:8px 0 6px;border:1px solid rgba(128,128,128,.6);border-radius:8px;overflow:hidden}.dm-seg label{position:relative;cursor:pointer}' +
            '.dm-seg input{position:absolute;inset:0;width:100%;height:100%;margin:0;opacity:0;cursor:pointer}.dm-seg span{display:block;padding:6px 18px;font-size:13px;border-left:1px solid rgba(128,128,128,.6)}' +
            '.dm-seg label:first-child span{border-left:0}.dm-seg input:checked+span{background:#1769c9;color:#fff}.dm-seg input:focus-visible+span{outline:2px solid #5aa6ff;outline-offset:-2px}#dm-apply:disabled{opacity:.4;cursor:default}</style>';
        var html = sw + '<div style="padding:18px 24px;font-size:14px;line-height:1.5">' +
            '<div><b>Dark filter</b> <span style="opacity:.7;font-size:13px">&nbsp;For your account only.</span></div>' +
            '<div class="dm-seg" role="radiogroup" aria-label="Dark filter">' + seg("off", "Off") + seg("on", "On") + seg("auto", "Follow browser") + '</div>' +
            '<div id="dm-state" style="opacity:.7;font-size:13px;margin-bottom:2px"></div>' +
            '<div style="margin:12px 0 2px"><b>Keep original colors</b> <span style="opacity:.7;font-size:13px">&nbsp;Selectors, one per line, that keep their normal colors.</span></div>' +
            '<textarea id="dm-keep" rows="2" spellcheck="false" placeholder=".my-panel" style="' + box + '"></textarea>' +
            '<div style="margin:12px 0 2px"><b>Make dark</b> <span style="opacity:.7;font-size:13px">&nbsp;Selectors, one per line, made dark even where the theme skips them.</span></div>' +
            '<textarea id="dm-dark" rows="2" spellcheck="false" placeholder="iframe[src^=&quot;/my-app/&quot;]" style="' + box + '"></textarea>' +
            '<div style="margin:12px 0 2px"><b>Custom CSS</b> <span style="opacity:.7;font-size:13px">&nbsp;Added after the theme, on the desktop itself.</span></div>' +
            '<textarea id="dm-css" rows="3" spellcheck="false" placeholder="#some-id { opacity: .9; }" style="' + box + '"></textarea>' +
            '<div style="display:flex;gap:12px;align-items:center;margin-top:12px">' +
            '<button type="button" id="dm-apply" disabled style="padding:6px 18px;border:0;border-radius:6px;background:#1769c9;color:#fff;cursor:pointer">Apply</button>' +
            '<span id="dm-msg" role="status" style="font-size:13px"></span></div></div>';
        this.callParent([Ext.apply({
            width: 560, height: 520, minWidth: 420, minHeight: 420,
            layout: "fit",
            items: [{
                xtype: "box", autoEl: {tag: "div"}, html: html,
                listeners: {
                    afterrender: function (b) {
                        var q = function (id) { return b.el.dom.querySelector(id); }, dm = window.DsmDarkFilter, s = dm.settings();
                        var radios = b.el.dom.querySelectorAll('input[name="dm-mode"]'), keep = q("#dm-keep"), dark = q("#dm-dark"), css = q("#dm-css"), msg = q("#dm-msg"), apply = q("#dm-apply");
                        keep.value = s.keep; dark.value = s.dark; css.value = s.css;
                        var saved = {keep: s.keep, dark: s.dark, css: s.css};
                        // the radio shows the saved mode; the line under it says what the desktop does now
                        var NOTE = {off: "The desktop stays light.", on: "The desktop is always dark.", auto: "Dark when your browser or system is dark. Now: "};
                        function sync() {
                            var mode = dm.settings().mode;
                            Array.prototype.forEach.call(radios, function (r) { r.checked = r.value === mode; });
                            q("#dm-state").textContent = NOTE[mode] + (mode === "auto" ? (dm.browserDark() ? "dark." : "light.") : "");
                        }
                        sync();
                        dm.changed.push(function () { if (document.body.contains(radios[0])) { sync(); } });
                        Array.prototype.forEach.call(radios, function (r) { r.onchange = function () { if (r.checked) { dm.saveMode(r.value); sync(); } }; });   // live, like a light switch
                        function say(t, color) { msg.textContent = t; msg.style.color = color || "inherit"; }
                        // Apply is only for the two text boxes: enabled when one changed and nothing in them is an error
                        function refresh() {
                            var r = dm.check(keep.value, css.value, dark.value), changed = keep.value !== saved.keep || dark.value !== saved.dark || css.value !== saved.css;
                            apply.disabled = !changed || r.errors.length > 0;
                            if (r.errors.length) { say(r.errors[0], "#d9534f"); } else if (r.warnings.length) { say(r.warnings[0], "#e0a020"); } else { say(""); }
                        }
                        keep.oninput = refresh; dark.oninput = refresh; css.oninput = refresh;
                        apply.onclick = function () {
                            if (!dm.saveRules(keep.value, css.value, dark.value)) { refresh(); return; }
                            saved = {keep: keep.value, dark: dark.value, css: css.value}; apply.disabled = true;
                            var r = dm.check(keep.value, css.value, dark.value); say(r.warnings.length ? "Applied. " + r.warnings[0] : "Applied.", r.warnings.length ? "#e0a020" : "");
                        };
                    }
                }
            }]
        }, cfg)]);
    }
});
