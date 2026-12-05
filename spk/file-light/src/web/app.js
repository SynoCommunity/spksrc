// File Light: a disk usage map for DSM, built only on File Station's own WebAPI.
// Everything is read as the signed-in user (File Station checks each path against that user's permissions),
// so the package needs no service, no root and no extra shared-folder grants.
(function () {
    "use strict";

    var RINGS = 4;               // rings drawn around the middle
    var HUB = 48, RING_W = 48;   // the gradient in index.html repeats every RING_W and starts at HUB: keep them equal
    var MIN_SWEEP = 0.006;       // radians; thinner arcs are not drawn
    var EXPAND_FRACTION = 0.01;  // a folder is opened one level further only when it is at least this share of the focus
    var CONCURRENCY = 6;
    var PAGE = 1000;

    // ---- DSM session ----------------------------------------------------------------------------------------------
    var token = "";
    var m = /[#&]t=([^&]*)/.exec(location.hash);
    if (m) { token = decodeURIComponent(m[1]); }
    if (!token) { try { token = window.parent._S("SynoToken") || ""; } catch (e) { /* not inside DSM */ } }
    try { history.replaceState(null, "", location.pathname + location.search); } catch (e) { /* srcdoc and similar */ }

    // ---- follow the DSM window's colours ----------------------------------------------------------------------------
    // The page sits in a DSM window (same origin, so the window can be read). DSM's colours decide light or dark, not the browser's
    // setting: a stock DSM window is white, a theme can restyle it, and the Dark Filter package inverts the whole
    // desktop afterwards (its computed colours stay light, so this page stays light and the filter makes it dark like the rest).
    function parseRgb(str) {
        var m = /rgba?\(\s*(\d+)[ ,]+(\d+)[ ,]+(\d+)(?:[ ,/]+([\d.]+%?))?/.exec(str || "");
        if (!m) { return null; }
        var a = m[4] === undefined ? 1 : (m[4].slice(-1) === "%" ? parseFloat(m[4]) / 100 : parseFloat(m[4]));
        return { r: +m[1], g: +m[2], b: +m[3], a: a };
    }
    function luminance(c) { return (0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b) / 255; }
    var themeKey = "";
    function followDsm() {
        try {
            var fe = window.frameElement, pw = window.parent;
            if (!fe || !pw || pw === window) { return; }
            var bg = null, el = fe.parentElement;
            while (el && !bg) {
                var c = parseRgb(pw.getComputedStyle(el).backgroundColor);
                if (c && c.a >= 0.5) { bg = c; }
                el = el.parentElement;
            }
            var cs = pw.getComputedStyle(fe.parentElement);
            var fg = parseRgb(cs.color);
            if (!bg || !fg) { return; }
            // the Dark Filter package inverts the whole desktop with a CSS filter; the chart and the legend bars undo that for themselves
            var inverted = /invert/.test(pw.getComputedStyle(pw.document.body).filter + pw.getComputedStyle(pw.document.documentElement).filter);
            var key = [bg.r, bg.g, bg.b, fg.r, fg.g, fg.b, cs.fontFamily, inverted].join(",");
            if (key === themeKey) { return; }
            themeKey = key;
            var root = document.documentElement;
            root.style.setProperty("--bg", "rgb(" + bg.r + "," + bg.g + "," + bg.b + ")");
            root.style.setProperty("--fg", "rgb(" + fg.r + "," + fg.g + "," + fg.b + ")");
            if (cs.fontFamily) { root.style.setProperty("--font", cs.fontFamily); }
            root.setAttribute("data-theme", luminance(bg) < 0.5 ? "dark" : "light");
            if (inverted) { root.setAttribute("data-inverted", ""); } else { root.removeAttribute("data-inverted"); }
        } catch (e) { /* not inside DSM: the light defaults stay */ }
    }
    followDsm();
    setInterval(followDsm, 1500);
    window.addEventListener("focus", followDsm);

    function store(key, value) { try { if (value === undefined) { return localStorage.getItem("file-light." + key); } localStorage.setItem("file-light." + key, value); } catch (e) { /* storage unavailable */ } return null; }

    // ---- request queue: newest request first, a few at a time, queued work can be dropped ----------------------
    var CANCELLED = new Error("cancelled");
    CANCELLED.cancelled = true;
    var active = 0, waiting = [];
    function pump() { while (active < CONCURRENCY && waiting.length) { waiting.shift().run(); } }
    function limited(fn) {
        return new Promise(function (ok, fail) {
            waiting.unshift({
                fail: fail,
                run: function () {
                    active++;
                    fn().then(ok, fail).then(function () { active--; pump(); });
                }
            });
            pump();
        });
    }
    function dropQueued() {
        var w = waiting;
        waiting = [];
        w.forEach(function (x) { x.fail(CANCELLED); });
    }

    function api(name, version, method, params) {
        var body = new URLSearchParams(Object.assign({ api: name, version: String(version), method: method }, params || {}));
        return fetch("/webapi/entry.cgi", {
            method: "POST", credentials: "same-origin",
            headers: { "X-SYNO-TOKEN": token, "Content-Type": "application/x-www-form-urlencoded" },
            body: body
        }).then(function (r) { return r.json(); }).then(function (j) {
            if (!j || j.success !== true) {
                var code = j && j.error ? j.error.code : 0;
                var e = new Error("DSM error " + code + " in " + name + "." + method);
                e.code = code;
                throw e;
            }
            return j.data;
        });
    }

    function wait(ms) { return new Promise(function (ok) { setTimeout(ok, ms); }); }

    // ---- scan bookkeeping ---------------------------------------------------------------------------------------
    var focus = null, generation = 0, pending = 0, lastError = "";
    var scanning = false, stopped = false, scanStart = 0, scanFolders = 0, scanItems = 0, scanMeasured = 0, summary = "";

    // ---- tree --------------------------------------------------------------------------------------------------------
    var nodes = {};
    var root;
    function makeRoot() {
        nodes = {};
        root = { path: "", name: "All shared folders", isdir: true, size: null, kids: null, parent: null, items: 0, count: null, dirs: null, mtime: null, real: null };
        nodes[""] = root;
    }
    function child(parent, path, name, isdir, size) {
        var n = nodes[path];
        if (n) { return n; }
        n = { path: path, name: name, isdir: isdir, size: isdir ? null : size, kids: null, parent: parent, items: 0, count: null, dirs: null, mtime: null, real: null };
        nodes[path] = n;
        return n;
    }

    var kidPromises = {}, sizePromises = {};

    function listAll(path) {
        var out = [];
        function page(offset) {
            return limited(function () {
                return api("SYNO.FileStation.List", 2, "list", {
                    folder_path: path, additional: JSON.stringify(["size", "time", "real_path"]), limit: String(PAGE), offset: String(offset)
                });
            }).then(function (d) {
                var files = d.files || [];
                out = out.concat(files);
                return (files.length === PAGE && out.length < d.total) ? page(offset + PAGE) : out;
            });
        }
        return page(0);
    }

    function ensureKids(node) {
        if (node.kids) { return Promise.resolve(node.kids); }
        if (kidPromises[node.path]) { return kidPromises[node.path]; }
        var p;
        if (node === root) {
            p = limited(function () { return api("SYNO.FileStation.List", 2, "list_share", { limit: "1000", additional: JSON.stringify(["time", "real_path"]) }); }).then(function (d) {
                var shares = (d.shares || []).map(function (s) {
                    var c = child(root, s.path, s.name, true, null);
                    c.mtime = s.additional && s.additional.time ? s.additional.time.mtime : null;
                    c.real = s.additional ? s.additional.real_path || null : null;
                    return c;
                });
                // a share whose folder lies inside another share (home inside homes) holds the same bytes: keep it listed, count it once
                shares.forEach(function (c) {
                    c.nested = !!c.real && shares.some(function (o) { return o !== c && o.real && c.real.indexOf(o.real + "/") === 0; });
                });
                return shares;
            });
        } else {
            p = listAll(node.path).then(function (files) {
                scanFolders++;
                scanItems += files.length;
                return files.map(function (f) {
                    var sz = f.additional && typeof f.additional.size === "number" ? f.additional.size : 0;
                    var c = child(node, f.path, f.name, !!f.isdir, sz);
                    c.mtime = f.additional && f.additional.time ? f.additional.time.mtime : null;
                    c.real = f.additional ? f.additional.real_path || null : null;
                    return c;
                });
            });
        }
        kidPromises[node.path] = p.then(function (kids) {
            node.kids = kids;
            node.items = kids.length;
            return kids;
        }, function (e) {
            delete kidPromises[node.path];
            throw e;
        });
        return kidPromises[node.path];
    }

    function dirSize(path) {
        var id = null;
        return limited(function () { return api("SYNO.FileStation.DirSize", 2, "start", { path: JSON.stringify([path]) }); })
            .then(function (s) {
                id = s.taskid;
                function poll(n) {
                    return limited(function () { return api("SYNO.FileStation.DirSize", 2, "status", { taskid: JSON.stringify(id) }); })
                        .then(function (st) {
                            if (st.finished) { return st; }
                            if (n > 600) { throw new Error("DirSize timed out for " + path); }
                            return wait(n < 5 ? 150 : 600).then(function () { return poll(n + 1); });
                        });
                }
                return poll(0);
            })
            .then(function (st) {
                api("SYNO.FileStation.DirSize", 2, "stop", { taskid: JSON.stringify(id) }).catch(function () { /* best effort */ });
                return st;
            }, function (e) {
                if (id) { api("SYNO.FileStation.DirSize", 2, "stop", { taskid: JSON.stringify(id) }).catch(function () { /* best effort */ }); }
                throw e;
            });
    }

    function ensureSize(node) {
        if (node.size !== null) { return Promise.resolve(node.size); }
        if (sizePromises[node.path]) { return sizePromises[node.path]; }
        var p;
        if (node === root) {
            p = ensureKids(root).then(function (kids) {
                return Promise.all(kids.map(ensureSize)).then(function () {
                    var own = kids.filter(function (k) { return !k.nested; });
                    root.count = own.reduce(function (a, k) { return a + (k.count || 0); }, 0);
                    root.dirs = own.reduce(function (a, k) { return a + (k.dirs || 0); }, 0);
                    return own.reduce(function (a, k) { return a + k.size; }, 0);
                });
            });
        } else {
            p = dirSize(node.path).then(function (st) {
                node.count = (st.num_dir || 0) + (st.num_file || 0);
                node.dirs = st.num_dir || 0;
                return st.total_size;
            });
        }
        sizePromises[node.path] = p.then(function (size) {
            node.size = size;
            scanMeasured++;
            return size;
        }, function (e) {
            delete sizePromises[node.path];
            throw e;
        });
        return sizePromises[node.path];
    }

    // ---- scanning one focus -------------------------------------------------------------------------------------
    var rafId = 0;
    function scheduleRender() {
        if (rafId) { return; }
        rafId = requestAnimationFrame(function () { rafId = 0; render(); });
    }

    function track(promise) {
        pending++;
        scheduleRender();
        return promise.then(function (v) { pending--; scheduleRender(); return v; },
            function (e) {
                pending--;
                if (!e.cancelled && !stopped) { lastError = e.message; }
                scheduleRender();
            });
    }

    function expand(node, depth, gen, focusSize) {
        return track(ensureKids(node)).then(function () {
            if (gen !== generation || !node.kids) { return; }
            var dirs = node.kids.filter(function (k) { return k.isdir; });
            return Promise.all(dirs.map(function (k) { return track(ensureSize(k)); })).then(function () {
                if (gen !== generation || depth >= RINGS) { return; }
                var limit = focusSize * EXPAND_FRACTION;
                return Promise.all(dirs.filter(function (k) { return k.size !== null && k.size >= limit && k.size > 0; })
                    .map(function (k) { return expand(k, depth + 1, gen, focusSize); }));
            });
        });
    }

    function secs() { return ((Date.now() - scanStart) / 1000).toFixed(1); }
    function num(n) { return Number(n).toLocaleString("en-US"); }
    function label(n) {
        if (n !== root) { return n.name; }
        var c = root.kids ? root.kids.length : 0;
        return c ? c + " shared folder" + (c === 1 ? "" : "s") : "shared folders";
    }

    function finish(gen) {
        if (gen !== generation) { return; }   // superseded or stopped: that path already set the status
        scanning = false;
        if (focus.size === null) {
            summary = "Could not scan " + label(focus) + (lastError ? ": " + lastError : "");
        } else {
            summary = "Scanned " + label(focus) + ": " + fmt(focus.size) + " in " + num(focus.count || 0) + " items" +
                (focus.dirs !== null ? " (" + num(focus.dirs) + " folders)" : "") + ", took " + secs() + " s";
        }
        scheduleRender();
    }

    function go(node) {
        dropQueued();
        stopped = false;
        focus = node;
        var gen = ++generation;
        lastError = "";
        scanning = true; scanStart = Date.now(); scanFolders = 0; scanItems = 0; scanMeasured = 0; summary = "";
        clearChart();
        render();
        track(ensureSize(node)).then(function () {
            if (gen !== generation) { return; }
            render();
            return expand(node, 1, gen, node.size || 0);
        }).then(function () { finish(gen); }, function () { finish(gen); });
    }

    function stopScan() {
        stopped = true;
        generation++;            // running expansions notice and stop starting new work
        dropQueued();
        if (scanning) {
            scanning = false;
            summary = "Stopped after " + secs() + " s: " + num(scanMeasured) + " folders measured, " + num(scanItems) + " items listed. Showing what was found so far.";
        }
        render();
    }

    function rescan() {
        var path = focus ? focus.path : "";
        kidPromises = {}; sizePromises = {}; expanded = {}; selected = null;
        makeRoot();
        if (path) {
            // walk back down to the folder that was open
            var parts = path.split("/").filter(Boolean), cur = root, acc = "";
            parts.forEach(function (p) { acc += "/" + p; cur = child(cur, acc, p, true, null); });
            go(cur);
        } else { go(root); }
    }

    // ---- icons (Material Icons, Apache License 2.0, inlined so nothing is fetched) ---------------------------------------
    var ICONS = {
        arrow_back: "M20 11H7.83l5.59-5.59L12 4l-8 8 8 8 1.41-1.41L7.83 13H20v-2z",
        home: "M10 20v-6h4v6h5v-8h3L12 3 2 12h3v8z",
        refresh: "M17.65 6.35C16.2 4.9 14.21 4 12 4c-4.42 0-7.99 3.58-7.99 8s3.57 8 7.99 8c3.73 0 6.84-2.55 7.73-6h-2.08c-.82 2.33-3.04 4-5.65 4-3.31 0-6-2.69-6-6s2.69-6 6-6c1.66 0 3.14.69 4.22 1.78L13 11h7V4l-2.35 2.35z",
        chevron_right: "M10 6L8.59 7.41 13.17 12l-4.58 4.59L10 18l6-6z",
        expand_more: "M16.59 8.59L12 13.17 7.41 8.59 6 10l6 6 6-6z"
    };
    var NS = "http://www.w3.org/2000/svg";
    function icon(name) {
        var s = document.createElementNS(NS, "svg");
        s.setAttribute("viewBox", "0 0 24 24");
        s.setAttribute("class", "i");
        s.setAttribute("aria-hidden", "true");
        var p = document.createElementNS(NS, "path");
        p.setAttribute("d", ICONS[name]);
        s.appendChild(p);
        return s;
    }
    Array.prototype.forEach.call(document.querySelectorAll("[data-icon]"), function (b) { b.appendChild(icon(b.getAttribute("data-icon"))); });

    // ---- helpers ----------------------------------------------------------------------------------------------------
    var svg = document.getElementById("chart");
    var rowsEl = document.getElementById("rows");
    var crumbs = document.getElementById("crumbs");
    var tip = document.getElementById("tip");
    var refreshBtn = document.getElementById("refresh");

    function fmt(b) {
        if (b === null || b === undefined) { return "..."; }
        var u = ["B", "kB", "MB", "GB", "TB", "PB"], i = 0;
        while (b >= 1000 && i < u.length - 1) { b /= 1000; i++; }
        return (i === 0 ? String(b) : b.toFixed(b >= 100 ? 0 : 1)) + " " + u[i];
    }
    function items(n) {
        if (n.count === null || n.count === undefined) { return n.isdir ? "..." : ""; }
        return num(n.count) + (n.count === 1 ? " item" : " items");
    }
    function ago(sec) {
        if (!sec) { return ""; }
        var days = Math.floor((Date.now() / 1000 - sec) / 86400);
        if (days <= 0) { return "Today"; }
        if (days === 1) { return "Yesterday"; }
        if (days < 60) { return days + " days"; }
        if (days < 730) { return Math.round(days / 30) + " months"; }
        return Math.round(days / 365) + " years";
    }
    function pctText(n) { return n < 0.5 ? "0" : String(Math.round(n)); }

    // ---- chart --------------------------------------------------------------------------------------------------------
    // Arcs are kept between renders, keyed by path, so new ones can fade in and existing ones are only touched when they change.
    var gArcs = document.createElementNS(NS, "g");
    gArcs.setAttribute("id", "arcs");
    var gGloss = document.createElementNS(NS, "g");
    gGloss.setAttribute("id", "gloss");
    var hub = document.createElementNS(NS, "circle");
    hub.setAttribute("id", "hub");
    hub.setAttribute("r", HUB - 3);
    hub.addEventListener("click", function () { if (focus && focus.parent) { go(focus.parent); } });
    hub.addEventListener("contextmenu", function (e) { e.preventDefault(); showMenu(e, focus); });
    var t1 = document.createElementNS(NS, "text");
    t1.setAttribute("class", "t1"); t1.setAttribute("y", "-1");
    var t2 = document.createElementNS(NS, "text");
    t2.setAttribute("class", "t2"); t2.setAttribute("y", "15");
    svg.appendChild(gArcs); svg.appendChild(gGloss); svg.appendChild(hub); svg.appendChild(t1); svg.appendChild(t2);

    var arcEls = {}, glossEls = {}, nodeFill = {};   // nodeFill: ring colour per path, reused by the table as a legend

    function clearChart() {
        arcEls = {}; glossEls = {};
        while (gArcs.firstChild) { gArcs.removeChild(gArcs.firstChild); }
        while (gGloss.firstChild) { gGloss.removeChild(gGloss.firstChild); }
    }

    function hueAt(angle) { return (130 + 360 * angle / (Math.PI * 2)) % 360; }
    function color(angleMid, depth) { return "hsl(" + hueAt(angleMid).toFixed(0) + ",70%," + Math.max(36, 60 - (depth - 1) * 6) + "%)"; }

    function polar(r, a) { return [Math.sin(a) * r, -Math.cos(a) * r]; }
    function arcPath(r0, r1, a0, a1) {
        var sweep = a1 - a0;
        if (sweep >= Math.PI * 2 - 1e-4) { a1 = a0 + Math.PI * 2 - 1e-4; sweep = a1 - a0; }
        var large = sweep > Math.PI ? 1 : 0;
        var p0 = polar(r1, a0), p1 = polar(r1, a1), p2 = polar(r0, a1), p3 = polar(r0, a0);
        function f(p) { return p[0].toFixed(2) + "," + p[1].toFixed(2); }
        return "M" + f(p0) + "A" + r1 + "," + r1 + " 0 " + large + " 1 " + f(p1) + "L" + f(p2) +
            "A" + r0 + "," + r0 + " 0 " + large + " 0 " + f(p3) + "Z";
    }

    function sortedBySize(node) {
        return (node.kids || []).filter(function (k) { return k.size !== null && k.size > 0 && !k.nested; })
            .sort(function (a, b) { return b.size - a.size; });
    }

    function layout(node, a0, a1, depth, out) {
        if (depth > RINGS || !node.kids) { return; }
        var kids = sortedBySize(node);
        var sum = kids.reduce(function (s, k) { return s + k.size; }, 0);
        var total = Math.max(node.size || 0, sum);
        if (total <= 0) { return; }
        var angle = a0, span = a1 - a0;
        kids.forEach(function (k) {
            var sweep = span * k.size / total;
            if (sweep >= MIN_SWEEP) {
                out.push({ node: k, depth: depth, a0: angle, a1: angle + sweep });
                if (k.isdir) { layout(k, angle, angle + sweep, depth + 1, out); }
            }
            angle += sweep;
        });
    }

    function fadeIn(el) {
        el.classList.add("enter");          // classList, not the class string: hover adds "hl" in between and would defeat a string replace
        void el.getBoundingClientRect();   // flush styles so the transition starts from opacity 0
        requestAnimationFrame(function () { el.classList.remove("enter"); });
    }

    function renderChart() {
        var arcs = [], seen = {};
        nodeFill = {};
        layout(focus, 0, Math.PI * 2, 1, arcs);
        arcs.forEach(function (a) {
            var key = a.node.path;
            seen[key] = true;
            var d = arcPath(HUB + (a.depth - 1) * RING_W, HUB + a.depth * RING_W, a.a0, a.a1);
            var fill = color((a.a0 + a.a1) / 2, a.depth);
            nodeFill[key] = fill;
            var p = arcEls[key], g = glossEls[key];
            if (!p) {
                p = document.createElementNS(NS, "path");
                g = document.createElementNS(NS, "path");
                g.setAttribute("class", "gloss");
                g.setAttribute("fill", "url(#shine)");
                if (!a.node.isdir) { p.setAttribute("class", "file"); }
                (function (node) {
                    p.addEventListener("mouseenter", function (e) { setHover(node, e); });
                    p.addEventListener("mousemove", moveTip);
                    p.addEventListener("mouseleave", function () { setHover(null); });
                    p.addEventListener("click", function () { if (node.isdir) { go(node); } else { select(node); } });
                    p.addEventListener("contextmenu", function (e) { e.preventDefault(); showMenu(e, node); });
                }(a.node));
                p.setAttribute("d", d); g.setAttribute("d", d);
                p.setAttribute("fill", fill);
                p.__d = d; p.__f = fill;
                gArcs.appendChild(p); gGloss.appendChild(g);
                arcEls[key] = p; glossEls[key] = g;
                fadeIn(p); fadeIn(g);
                return;
            }
            if (p.__d !== d) { p.setAttribute("d", d); g.setAttribute("d", d); p.__d = d; }
            if (p.__f !== fill) { p.setAttribute("fill", fill); p.__f = fill; }
        });
        Object.keys(arcEls).forEach(function (key) {
            if (!seen[key]) {
                gArcs.removeChild(arcEls[key]); gGloss.removeChild(glossEls[key]);
                delete arcEls[key]; delete glossEls[key];
            }
        });
        hub.setAttribute("class", focus.parent ? "up" : "");
        t1.textContent = fmt(focus.size);
        t2.textContent = focus.count === null ? "" : num(focus.count) + " items";
    }

    // ---- tree table -----------------------------------------------------------------------------------------------
    var expanded = {}, selected = null, sortKey = "size", sortAsc = false;

    function cmp(a, b) {
        var r;
        if (sortKey === "name") { var x = a.name.toLowerCase(), y = b.name.toLowerCase(); r = x < y ? -1 : (x > y ? 1 : 0); }
        else if (sortKey === "count") { r = (a.count || 0) - (b.count || 0); }
        else if (sortKey === "mtime") { r = (a.mtime || 0) - (b.mtime || 0); }
        else { r = (a.size || 0) - (b.size || 0); }
        return sortAsc ? r : -r;
    }

    function visibleRows(node, level, out) {
        (node.kids || []).slice().sort(cmp).forEach(function (k) {
            out.push({ node: k, level: level });
            if (k.isdir && expanded[k.path] && k.kids) { visibleRows(k, level + 1, out); }
        });
        return out;
    }

    // the ring colour of a row; rows too small or too deep for the chart take their nearest drawn ancestor's colour
    function fillFor(node) {
        for (var n = node; n && n !== focus; n = n.parent) { if (nodeFill[n.path]) { return nodeFill[n.path]; } }
        return null;
    }

    function cell(cls, text) {
        var td = document.createElement("td");
        td.className = cls;
        td.textContent = text;
        return td;
    }

    var rowEls = {};

    function row(node, level, parentSize, isRoot) {
        var tr = document.createElement("tr");
        tr.className = "row" + (isRoot ? " rootrow" : "") + (selected === node ? " sel" : "");
        var nm = document.createElement("td");
        nm.className = "nm";
        var box = document.createElement("div");
        box.style.paddingLeft = (level * 16) + "px";
        var ex = document.createElement("button");
        ex.type = "button";
        ex.className = "exp" + (node.isdir && !isRoot ? "" : " none");
        if (node.isdir && !isRoot) {
            ex.appendChild(icon(expanded[node.path] ? "expand_more" : "chevron_right"));
            ex.addEventListener("click", function (e) { e.stopPropagation(); toggle(node); });
        }
        box.appendChild(ex);
        if (!isRoot) {
            var pct = parentSize > 0 && node.size !== null ? 100 * node.size / parentSize : 0;
            var chip = document.createElement("span");
            chip.className = "pct";
            chip.style.setProperty("--p", Math.min(100, pct).toFixed(1) + "%");
            var fillColor = fillFor(node);
            if (fillColor) { chip.style.setProperty("--c", fillColor); }
            chip.textContent = node.size === null ? "" : pctText(pct) + " %";
            box.appendChild(chip);
        }
        var name = document.createElement("span");
        name.className = "name";
        name.textContent = isRoot && node === root ? "All shared folders" : node.name;
        name.title = node.path || "/";
        box.appendChild(name);
        nm.appendChild(box);
        tr.appendChild(nm);
        tr.appendChild(cell("sz", fmt(node.size)));
        tr.appendChild(cell("ct", items(node)));
        tr.appendChild(cell("md", ago(node.mtime)));
        tr.addEventListener("click", function () { select(node); });
        tr.addEventListener("contextmenu", function (e) { e.preventDefault(); select(node); showMenu(e, node); });
        tr.addEventListener("dblclick", function () { if (node.isdir && !isRoot) { go(node); } });
        tr.addEventListener("mouseenter", function (e) { setHover(node, e, true); });
        tr.addEventListener("mouseleave", function () { setHover(null); });
        rowEls[node.path] = tr;
        return tr;
    }

    function renderTree() {
        rowEls = {};
        var frag = document.createDocumentFragment();
        frag.appendChild(row(focus, 0, 0, true));
        visibleRows(focus, 0, []).forEach(function (r) {
            frag.appendChild(row(r.node, r.level, r.node.parent ? r.node.parent.size : 0, false));
        });
        while (rowsEl.firstChild) { rowsEl.removeChild(rowsEl.firstChild); }
        rowsEl.appendChild(frag);
        Array.prototype.forEach.call(document.querySelectorAll("#tree th"), function (th) {
            var k = th.getAttribute("data-sort");
            th.classList.toggle("sorted", k === sortKey);
            th.classList.toggle("asc", k === sortKey && sortAsc);
        });
    }

    function toggle(node) {
        if (expanded[node.path]) { delete expanded[node.path]; renderTree(); return; }
        expanded[node.path] = true;
        stopped = false;
        renderTree();
        track(ensureKids(node)).then(function () {
            if (!node.kids) { return; }
            node.kids.forEach(function (k) { if (k.isdir) { track(ensureSize(k)); } });
            renderTree();
        });
    }

    // sorting: click a column header; click again to reverse
    Array.prototype.forEach.call(document.querySelectorAll("#tree th"), function (th) {
        th.addEventListener("click", function () {
            var k = th.getAttribute("data-sort");
            if (sortKey === k) { sortAsc = !sortAsc; } else { sortKey = k; sortAsc = (k === "name"); }
            store("sort", sortKey + (sortAsc ? ":asc" : ":desc"));
            renderTree();
        });
    });
    (function () {
        var saved = (store("sort") || "").split(":");
        if (/^(name|size|count|mtime)$/.test(saved[0])) { sortKey = saved[0]; sortAsc = saved[1] === "asc"; }
    }());

    // column widths: drag the grip on the left edge of Size, Contents or Modified (the Folder column takes the rest)
    var COLS = { sz: [66, 50], ct: [82, 50], md: [70, 50] };   // default width, minimum width
    (function () {
        var saved = {};
        try { saved = JSON.parse(store("cols") || "{}"); } catch (e) { /* ignore */ }
        Object.keys(COLS).forEach(function (k) {
            var w = typeof saved[k] === "number" ? saved[k] : COLS[k][0];
            document.getElementById("col-" + k).style.width = Math.max(COLS[k][1], Math.min(480, w)) + "px";
        });
        Array.prototype.forEach.call(document.querySelectorAll(".grip"), function (grip) {
            var k = grip.getAttribute("data-col"), col = document.getElementById("col-" + k);
            grip.addEventListener("click", function (e) { e.stopPropagation(); });   // never counts as a sort click
            grip.addEventListener("pointerdown", function (e) {
                e.preventDefault(); e.stopPropagation();
                var startX = e.clientX, startW = parseFloat(col.style.width) || COLS[k][0];
                grip.setPointerCapture(e.pointerId);
                grip.classList.add("drag");
                document.body.classList.add("dragging");
                function move(ev) { col.style.width = Math.max(COLS[k][1], Math.min(480, startW + (startX - ev.clientX))) + "px"; }
                function up() {
                    grip.removeEventListener("pointermove", move); grip.removeEventListener("pointerup", up); grip.removeEventListener("pointercancel", up);
                    grip.classList.remove("drag"); document.body.classList.remove("dragging");
                    var out = {};
                    Object.keys(COLS).forEach(function (c) { out[c] = parseFloat(document.getElementById("col-" + c).style.width); });
                    store("cols", JSON.stringify(out));
                }
                grip.addEventListener("pointermove", move); grip.addEventListener("pointerup", up); grip.addEventListener("pointercancel", up);
            });
            grip.addEventListener("dblclick", function (e) { e.stopPropagation(); col.style.width = COLS[k][0] + "px"; });
        });
    }());

    // splitter: the table gets a share of the window, so both panels (and the SVG chart, which scales to fit) keep their proportions
    (function () {
        var main = document.querySelector("main"), tree = document.getElementById("tree"), split = document.getElementById("split");
        var frac = parseFloat(store("split"));
        if (!(frac > 0.2 && frac < 0.8)) { frac = 0.52; }
        function apply() { tree.style.flexBasis = (frac * 100).toFixed(2) + "%"; }
        function clamp(f) {
            var w = main.clientWidth || 1;
            return Math.max(300 / w, Math.min(1 - 200 / w, f));
        }
        apply();
        split.addEventListener("pointerdown", function (e) {
            e.preventDefault();
            split.setPointerCapture(e.pointerId);
            split.classList.add("drag");
            document.body.classList.add("dragging");
            function move(ev) {
                var r = main.getBoundingClientRect();
                frac = clamp((ev.clientX - r.left) / r.width);
                apply();
            }
            function up() {
                split.removeEventListener("pointermove", move); split.removeEventListener("pointerup", up); split.removeEventListener("pointercancel", up);
                split.classList.remove("drag"); document.body.classList.remove("dragging");
                store("split", String(frac));
            }
            split.addEventListener("pointermove", move); split.addEventListener("pointerup", up); split.addEventListener("pointercancel", up);
        });
        split.addEventListener("dblclick", function () { frac = 0.52; apply(); store("split", String(frac)); });
        split.addEventListener("keydown", function (e) {
            if (e.key !== "ArrowLeft" && e.key !== "ArrowRight") { return; }
            e.preventDefault();
            frac = clamp(frac + (e.key === "ArrowRight" ? 0.02 : -0.02));
            apply(); store("split", String(frac));
        });
    }());

    // ---- selection, hover, tooltip ------------------------------------------------------------------------------
    var hovered = null;
    function setHover(node, e, fromRow) {
        if (hovered) {
            if (arcEls[hovered.path]) { arcEls[hovered.path].classList.remove("hl"); }
            if (rowEls[hovered.path]) { rowEls[hovered.path].classList.remove("hl"); }
        }
        hovered = node;
        if (!node) { tip.hidden = true; return; }
        if (arcEls[node.path]) { arcEls[node.path].classList.add("hl"); }
        if (rowEls[node.path] && !fromRow) { rowEls[node.path].classList.add("hl"); rowEls[node.path].scrollIntoView({ block: "nearest" }); }
        if (!fromRow && e) {
            while (tip.firstChild) { tip.removeChild(tip.firstChild); }
            var a = document.createElement("div"), b = document.createElement("div"), c = document.createElement("div");
            a.textContent = node.name + (node.isdir ? "/" : "");
            b.className = "p"; b.textContent = node.path;
            var pct = focus.size ? " (" + (100 * node.size / focus.size).toFixed(1) + "%)" : "";
            c.textContent = fmt(node.size) + pct + (node.isdir && node.count !== null ? ", " + items(node) : "");
            tip.appendChild(a); tip.appendChild(b); tip.appendChild(c);
            tip.hidden = false;
            moveTip(e);
        }
    }
    function moveTip(e) {
        var x = e.clientX + 14, y = e.clientY + 14;
        tip.style.left = Math.max(0, Math.min(x, window.innerWidth - tip.offsetWidth - 8)) + "px";
        tip.style.top = Math.max(0, Math.min(y, window.innerHeight - tip.offsetHeight - 8)) + "px";
    }
    function select(node) {
        selected = node;
        Array.prototype.forEach.call(rowsEl.children, function (tr) { tr.classList.remove("sel"); });
        if (rowEls[node.path]) { rowEls[node.path].classList.add("sel"); }
    }

    // ---- right-click menu ---------------------------------------------------------------------------------------
    // Deliberately read-only: nothing here changes a file. Deleting stays in File Station, which asks for its own confirmation.
    var menuEl = document.getElementById("menu");
    var flashMsg = "", flashTimer = 0;

    function flash(msg) {
        flashMsg = msg;
        clearTimeout(flashTimer);
        flashTimer = setTimeout(function () { flashMsg = ""; renderStatus(); }, 3000);
        renderStatus();
    }

    function copyText(text) {
        function fallback() {
            var ta = document.createElement("textarea");
            ta.value = text; ta.setAttribute("readonly", ""); ta.style.position = "fixed"; ta.style.opacity = "0";
            document.body.appendChild(ta); ta.select();
            var ok = false;
            try { ok = document.execCommand("copy"); } catch (e) { /* blocked */ }
            document.body.removeChild(ta);
            flash(ok ? "Copied " + text : "Could not copy to the clipboard");
        }
        if (navigator.clipboard && window.isSecureContext) {
            navigator.clipboard.writeText(text).then(function () { flash("Copied " + text); }, fallback);
        } else { fallback(); }
    }

    // File Station's own launch arguments (read from its onOpenDir): {opendir: path} opens a folder, {openfile: path} opens the folder holding a file
    function openInFileStation(node) {
        var arg = node.isdir ? { opendir: node.path } : { openfile: node.path };
        try {
            window.parent.SYNO.SDS.AppLaunch("SYNO.SDS.App.FileStation3.Instance", arg);
            flash("Opened " + node.path + " in File Station");
        } catch (e) { flash("File Station could not be opened from here"); }
    }

    function hideMenu() { menuEl.hidden = true; while (menuEl.firstChild) { menuEl.removeChild(menuEl.firstChild); } }

    function showMenu(e, node) {
        hideMenu();
        setHover(null);
        if (node === root) { return; }   // nothing to offer on the "all shared folders" row
        var entries = [
            { label: node.name + (node.isdir ? "/" : ""), head: true },
            { label: "Open in File Station", run: function () { openInFileStation(node); } },
            { label: "Copy path", run: function () { copyText(node.path); } }
        ];
        if (node.real) { entries.push({ label: "Copy full path (" + node.real.split("/")[1] + ")", run: function () { copyText(node.real); } }); }
        entries.forEach(function (en) {
            var el;
            if (en.sep) { el = document.createElement("div"); el.className = "sep"; el.setAttribute("role", "separator"); }
            else if (en.head) { el = document.createElement("div"); el.className = "head"; el.textContent = en.label; }
            else {
                el = document.createElement("button");
                el.type = "button"; el.setAttribute("role", "menuitem"); el.textContent = en.label;
                el.addEventListener("click", function () { hideMenu(); en.run(); });
            }
            menuEl.appendChild(el);
        });
        menuEl.hidden = false;
        menuEl.style.left = Math.max(0, Math.min(e.clientX, window.innerWidth - menuEl.offsetWidth - 4)) + "px";
        menuEl.style.top = Math.max(0, Math.min(e.clientY, window.innerHeight - menuEl.offsetHeight - 4)) + "px";
        var first = menuEl.querySelector("button");
        if (first) { first.focus(); }
    }

    document.addEventListener("pointerdown", function (e) { if (!menuEl.hidden && !menuEl.contains(e.target)) { hideMenu(); } });
    window.addEventListener("blur", hideMenu);
    window.addEventListener("resize", hideMenu);
    document.addEventListener("scroll", hideMenu, true);
    document.addEventListener("keydown", function (e) {
        if (menuEl.hidden) { return; }
        var btns = Array.prototype.slice.call(menuEl.querySelectorAll("button")), i = btns.indexOf(document.activeElement);
        if (e.key === "Escape") { hideMenu(); }
        else if (e.key === "ArrowDown") { e.preventDefault(); btns[(i + 1) % btns.length].focus(); }
        else if (e.key === "ArrowUp") { e.preventDefault(); btns[(i - 1 + btns.length) % btns.length].focus(); }
    });
    // the page's own menu replaces the browser's, except on text fields and the empty parts of the page
    document.addEventListener("contextmenu", function (e) { if (!menuEl.hidden || e.target.closest("#tree, #chart")) { e.preventDefault(); } });

    // ---- header and status --------------------------------------------------------------------------------------
    function renderCrumbs() {
        var chain = [];
        for (var n = focus; n; n = n.parent) { chain.unshift(n); }
        while (crumbs.firstChild) { crumbs.removeChild(crumbs.firstChild); }
        chain.forEach(function (n, i) {
            if (i > 0) {
                var s = document.createElement("span");
                s.className = "sep";
                s.appendChild(icon("chevron_right"));
                crumbs.appendChild(s);
            }
            var el = document.createElement(n === focus ? "span" : "button");
            if (n === focus) { el.className = "here"; } else { el.type = "button"; el.addEventListener("click", function () { go(n); }); }
            if (n === root) { el.appendChild(icon("home")); }
            el.appendChild(document.createTextNode(n === root ? "Shares" : n.name));
            crumbs.appendChild(el);
        });
        document.getElementById("back").disabled = !focus.parent;
    }

    function isBusy() { return scanning || (pending > 0 && !stopped); }

    var statusEl = document.getElementById("status");
    var ticker = 0;
    function renderStatus() {
        statusEl.className = lastError ? "err" : "";
        if (flashMsg) {
            statusEl.textContent = flashMsg;
        } else if (isBusy()) {
            statusEl.textContent = "Scanning " + label(focus) + "... " + num(scanMeasured) + " folders measured, " + num(scanItems) + " items listed (" + secs() + " s)";
        } else if (lastError && !summary) {
            statusEl.textContent = lastError;
        } else {
            statusEl.textContent = summary;
        }
    }

    function render() {
        if (!focus) { return; }
        renderChart();
        renderTree();
        renderCrumbs();
        var busy = isBusy();
        refreshBtn.classList.toggle("spin", busy);
        var label2 = busy ? "Stop scanning" : "Rescan";
        refreshBtn.title = label2;
        refreshBtn.setAttribute("aria-label", label2);
        if (busy && !ticker) { ticker = setInterval(renderStatus, 200); }
        if (!busy && ticker) { clearInterval(ticker); ticker = 0; }
        renderStatus();
    }

    document.getElementById("back").addEventListener("click", function () { if (focus.parent) { go(focus.parent); } });
    refreshBtn.addEventListener("click", function () { if (isBusy()) { stopScan(); } else { rescan(); } });

    makeRoot();
    go(root);
}());
