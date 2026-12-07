// A refresh (F5), a stray link or an accidental tab close would end every live terminal in this DSM page, so the browser asks
// first while at least one terminal is open. The listener is on the DSM page itself, which is where this file runs. It carries
// no data and the browser shows its own generic prompt. It counts the windows with a terminal, so it stays on until the last
// one closes. It is not set for a window that only shows the help page (nothing is lost there).
(function () {
    var live = 0;
    function ask(e) { e.preventDefault(); e.returnValue = ""; return ""; }
    var guard = {
        add: function () { if (live++ === 0) { window.addEventListener("beforeunload", ask); } },
        remove: function () { if (live > 0 && --live === 0) { window.removeEventListener("beforeunload", ask); } }
    };

    Ext.define("SYNO.SDS.WeTTY.Application", {
        extend: "SYNO.SDS.AppInstance",
        appWindowName: "SYNO.SDS.WeTTY.MainWindow"
    });

    Ext.define("SYNO.SDS.WeTTY.MainWindow", {
        extend: "SYNO.SDS.AppWindow",

        constructor: function (cfg) {
            this.appInstance = cfg.appInstance;   // DSM reads icon/app info from it during construction

            // Sign in as whoever is logged in to DSM; nothing is hardcoded and every user types their own password.
            // The name goes in the URL (WeTTY reads it as a fallback); the user name WeTTY actually uses is the one DSM
            // vouches for, which the gate in front of WeTTY sets after checking the DSM session (see service gate.js).
            var user = _S("user") || "";

            this.callParent([Ext.apply({
                width: 960, height: 600, minWidth: 480, minHeight: 300,
                layout: "fit",
                items: [{
                    xtype: "box",
                    autoEl: {tag: "iframe", frameborder: "0", style: "width:100%;height:100%;border:0;background:#000"}
                }]
            }, cfg)]);

            this.user = user;
            this.on("beforedestroy", function () { this.stopTitleSync(); this.guardOff(); }, this);
        },

        onOpen: function () {
            this.callParent(arguments);
            this.openPage();
            this.startTitleSync();
        },

        // DSM's nginx answers 404 (route missing, for example blocked by an Access Control Profile) or 502 (service down) before
        // any of WeTTY runs, and WeTTY's session check answers 403 (not signed in to DSM) or 503 (cannot verify). None of
        // those pages says anything useful. So ask first whether the page opens and show our own help page if not. The request
        // carries the DSM token (_S("SynoToken")); that is how the check proves this window belongs to a signed-in DSM session.
        openPage: function () {
            var win = this, frame = this.getEl().child("iframe"), user = encodeURIComponent(this.user), url = "/wetty/ssh/" + user;
            if (!frame) { return; }
            function help(code) { frame.dom.src = "/webman/3rdparty/wetty/unavailable.html?code=" + code + "#u=" + user; }
            fetch(url, {credentials: "same-origin", cache: "no-store", headers: {"X-SYNO-TOKEN": _S("SynoToken") || ""}}).then(function (r) {
                if (r.status >= 400) { help(r.status); } else { frame.dom.src = url; win.guardOn(); }
            }).catch(function () { help(0); });
        },

        // Ask before the page is left while this window shows a terminal (see the top of this file)
        guardOn: function () { if (!this.isDestroyed && !this.guarded) { this.guarded = true; guard.add(); } },
        guardOff: function () { if (this.guarded) { this.guarded = false; guard.remove(); } },

        // Follow the terminal's own title (set by the shell via OSC 0/2); the iframe is same-origin so it is readable.
        startTitleSync: function () {
            if (this.titleTimer) { return; }
            var win = this, last = "";
            this.titleTimer = window.setInterval(function () {
                try {
                    var frame = win.getEl().child("iframe");
                    var t = (frame && frame.dom.contentDocument && frame.dom.contentDocument.title) || "";
                    if (t && t !== last) {
                        last = t;
                        win.setTitle(t === "WeTTY" ? t : "WeTTY – " + t);
                    }
                } catch (e) { /* frame not ready */ }
            }, 1000);
        },
        stopTitleSync: function () {
            if (this.titleTimer) { window.clearInterval(this.titleTimer); this.titleTimer = null; }
        }
    });
})();
