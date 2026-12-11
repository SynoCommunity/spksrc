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

    // WeTTY draws the terminal edge to edge, so the first character of a line sits under the window's resize border and is
    // almost impossible to select with the mouse. Give the terminal a small margin (the iframe is same-origin). xterm.js fits
    // its grid to what is left, so no column is cut off. The margin takes the terminal's own background colour, which depends
    // on WeTTY's theme and exists only once the terminal is drawn, so the page is polled until the terminal exists. The frame is
    // kept hidden until then (and until xterm has re-fitted), so the text does not jump when the margin appears.
    function addGutter(frame) {
        try {
            var doc = frame.contentDocument, view = frame.contentWindow, vp = doc && doc.querySelector(".xterm-viewport");
            if (!vp) { return false; }
            var st = doc.getElementById("wetty-gutter");
            if (!st) { st = doc.createElement("style"); st.id = "wetty-gutter"; doc.head.appendChild(st); }
            var css = "html,body{background:" + view.getComputedStyle(vp).backgroundColor + "}.xterm{padding:6px 10px;box-sizing:border-box}";
            if (st.textContent !== css) { st.textContent = css; view.dispatchEvent(new Event("resize")); }
            return true;
        } catch (e) { return false; /* frame not ready, or not the terminal page */ }
    }
    // A new window opens with a terminal of 80 columns by 24 rows (the VT100 default). The cell size depends on the browser's
    // font, so it is measured from the live terminal (its screen size divided by its columns and rows), and the DSM window is
    // grown or shrunk by the difference. It is done while the frame is still hidden, so nothing visibly resizes. If the browser
    // window is too small for that, the window keeps the size it has and the terminal simply has fewer rows or columns.
    var COLS = 80, ROWS = 24, PAD_X = 20, PAD_Y = 12;
    function sizeWindow(win, frame) {
        try {
            var doc = frame.contentDocument, term = frame.contentWindow.wetty_term, sc = doc.querySelector(".xterm-screen"),
                vp = doc.querySelector(".xterm-viewport");
            if (win.hasSavedSize || !term || !sc || !vp || !term.cols || !term.rows) { return; }
            var cw = sc.clientWidth / term.cols, ch = sc.clientHeight / term.rows,
                scrollbar = frame.clientWidth - vp.clientWidth,
                dw = Math.ceil(COLS * cw) + PAD_X + scrollbar + 1 - frame.clientWidth,
                dh = Math.ceil(ROWS * ch) + PAD_Y + 1 - frame.clientHeight,
                w = win.getWidth() + dw, h = win.getHeight() + dh, room = Ext.getBody().getViewSize();
            if (w < win.minWidth || h < win.minHeight || w > room.width || h > room.height) { return; }
            win.setSize(w, h);
            frame.contentWindow.dispatchEvent(new Event("resize"));
        } catch (e) { /* keep the size the window has */ }
    }
    // Put the keyboard cursor in the terminal. The terminal page focuses itself when it loads, but the frame is hidden then
    // and a hidden element cannot take the focus, and DSM may hand the focus to the window frame after that, so it is done
    // again when the terminal is shown and whenever DSM activates the window (so a window clicked in the title bar is typeable).
    function focusTerminal(frame) {
        try {
            var w = frame.contentWindow;
            if (w && w.wetty_term) { w.focus(); w.wetty_term.focus(); }
        } catch (e) { /* frame not ready, or not the terminal page */ }
    }
    function showWhenReady(win, frame) {
        var tries = 0, shown = false;
        function show() { if (!shown) { shown = true; frame.style.visibility = ""; focusTerminal(frame); } }
        (function poll() {
            if (addGutter(frame)) {
                sizeWindow(win, frame);
                window.setTimeout(show, 150);
                window.setTimeout(function () { addGutter(frame); }, 1500);
                return;
            }
            if (++tries > 80) { show(); return; }   // about 4 s: never leave the window blank
            window.setTimeout(poll, 50);
        })();
    }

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
            // DSM gives every window the size and position this user last left the app at (the "restoreSizePos" user setting), so
            // a window that has one is not measured and resized again (that would undo a size the user chose); only a window
            // without one, the first ever, is sized to 80x24 below.
            try { var saved = cfg.appInstance.getUserSettings("restoreSizePos"); this.hasSavedSize = !!(saved && saved.width && saved.height); } catch (e) { this.hasSavedSize = false; }
            this.on("beforedestroy", function () { this.stopTitleSync(); this.guardOff(); }, this);
            this.on("activate", this.focusTerminal, this);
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
                if (r.status >= 400) { help(r.status); } else {
                    frame.dom.style.visibility = "hidden";
                    frame.dom.addEventListener("load", function () { showWhenReady(win, frame.dom); });
                    frame.dom.src = url; win.guardOn();
                }
            }).catch(function () { help(0); });
        },

        focusTerminal: function () {
            var frame = this.getEl() && this.getEl().child("iframe");
            if (frame) { focusTerminal(frame.dom); }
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
