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
        this.on("beforedestroy", this.stopTitleSync, this);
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
        var frame = this.getEl().child("iframe"), user = encodeURIComponent(this.user), url = "/wetty/ssh/" + user;
        if (!frame) { return; }
        function help(code) { frame.dom.src = "/webman/3rdparty/wetty/unavailable.html?code=" + code + "#u=" + user; }
        fetch(url, {credentials: "same-origin", cache: "no-store", headers: {"X-SYNO-TOKEN": _S("SynoToken") || ""}}).then(function (r) {
            if (r.status >= 400) { help(r.status); } else { frame.dom.src = url; }
        }).catch(function () { help(0); });
    },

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
