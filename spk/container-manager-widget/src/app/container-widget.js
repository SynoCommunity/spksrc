// Container Manager widget for the DSM desktop widget box: how many containers run, which ones need attention, and what the
// busiest ones use, at a glance. The data comes from Container Manager's own web API in the signed-in session
// (SYNO.Docker.Container list and SYNO.Docker.Container.Resource get), so there is no service and no extra login. Like
// Container Manager itself, it is for administrators.
// DSM's widget box is not a documented API: if something in it changes, the widget shows nothing, never an error.
(function () {
    var CW = window.ContainerWidget = {};

    // ---- what a container is doing -------------------------------------------------------------------------------------
    // "running", "unhealthy" (a health check failing), "restarting", "paused", "crashed" (stopped with an error), "stopped"
    CW.classify = function (c) {
        var s = (c && c.State) || {}, health = (s.Health && s.Health.Status) || "";
        if (s.Restarting) { return "restarting"; }
        if (s.Running) { return s.Paused ? "paused" : (health === "unhealthy" ? "unhealthy" : "running"); }
        return (s.Dead || (s.ExitCode && s.ExitCode !== 0)) ? "crashed" : "stopped";
    };
    var BAD = {unhealthy: 1, restarting: 1, crashed: 1}, WARN = {paused: 1, stopped: 1};
    CW.tone = function (kind) { return BAD[kind] ? "bad" : (WARN[kind] ? "warn" : "ok"); };

    // Per-user choices: how the busiest containers are ordered; containers that always get a row ("pinned"); containers that never
    // raise an alert ("muted": not counted, not flagged, but still listed by usage when running, for the one you stopped on
    // purpose); and containers that are not shown or counted at all ("hidden").
    CW.SORTS = {cpu: "CPU", memory: "Memory", name: "Name", uptime: "Uptime"};
    // the direction each sort starts in when picked: biggest first for the figures, A to Z for names, shortest uptime (newest) first
    CW.SORT_DIR = {cpu: "desc", memory: "desc", name: "asc", uptime: "asc"};
    CW.ROWS = 5;
    // Watermarks: past "warn" a figure turns amber, past "high" red, and a container past "high" is listed (and counted) like one
    // that needs attention, though it is running fine. CPU is in percent of the NAS, memory in MB (what the card shows).
    CW.DEFAULTS = {cpuWarn: 50, cpuHigh: 80, memWarn: 1024, memHigh: 2048};
    CW.LIMITS = {cpu: [1, 100], mem: [1, 1048576]};
    CW.prefs = function (raw) {
        var names = function (a) { return Array.isArray(a) ? a.filter(function (n) { return typeof n === "string" && n; }).slice(0, 50) : []; };
        raw = raw && typeof raw === "object" ? raw : {};
        var old = raw.sort === "newest";   // what "Uptime, ascending" used to be called
        var out = {sort: old ? "uptime" : (CW.SORTS[raw.sort] ? raw.sort : "cpu"), pinned: names(raw.pinned), muted: names(raw.muted), hidden: names(raw.hidden)};
        out.dir = raw.dir === "asc" || raw.dir === "desc" ? raw.dir : CW.SORT_DIR[out.sort];
        out.pinned = out.pinned.filter(function (n) { return out.hidden.indexOf(n) < 0; }).slice(0, CW.ROWS);   // hiding wins over pinning; a pin is a row
        ["cpu", "mem"].forEach(function (m) {
            var lim = CW.LIMITS[m], warn = Math.round(Number(raw[m + "Warn"])), high = Math.round(Number(raw[m + "High"]));
            if (!(warn >= lim[0] && warn <= lim[1])) { warn = CW.DEFAULTS[m + "Warn"]; }
            if (!(high >= lim[0] && high <= lim[1])) { high = CW.DEFAULTS[m + "High"]; }
            out[m + "Warn"] = Math.min(warn, high); out[m + "High"] = Math.max(warn, high);
        });
        return out;
    };
    CW.level = function (value, warn, high) { return value >= high ? "high" : (value >= warn ? "warn" : "ok"); };

    // The last few CPU readings of each container, kept while the page is open, for the little graphs
    CW.HISTORY = 30;
    CW.hist = {};
    CW.record = function (resources) {
        var seen = {};
        (resources || []).forEach(function (r) {
            if (!r || !r.name) { return; }
            var h = CW.hist[r.name] || (CW.hist[r.name] = {cpu: []});
            seen[r.name] = 1;
            h.cpu.push(Number(r.cpu) || 0);
            if (h.cpu.length > CW.HISTORY) { h.cpu.shift(); }
        });
        Object.keys(CW.hist).forEach(function (n) { if (!seen[n]) { delete CW.hist[n]; } });
    };
    // the comparator for a sort and direction: the figure asked for (flipped when descending), then a second figure, then the name
    var VALUE = {
        cpu: function (r) { return r.cpu; }, memory: function (r) { return r.memory; }, name: function (r) { return r.name; },
        uptime: function (r, now) { return r.started ? now - r.started : Infinity; }   // a container with no start time goes last
    };
    var THEN = {cpu: "memory", memory: "cpu"};
    function cmp(a, b) { return a < b ? -1 : (a > b ? 1 : 0); }
    CW.comparator = function (sort, dir, now) {
        var sign = dir === "desc" ? -1 : 1;
        return function (a, b) {
            var x = VALUE[sort](a, now), y = VALUE[sort](b, now);
            var d = x === y ? 0 : (x === Infinity ? 1 : (y === Infinity ? -1 : sign * cmp(x, y)));
            if (d) { return d; }
            if (THEN[sort]) { d = -cmp(VALUE[THEN[sort]](a, now), VALUE[THEN[sort]](b, now)); if (d) { return d; } }
            return a.name.localeCompare(b.name);
        };
    };
    // "3 h 12 min", "2 d 4 h", "45 s"
    CW.uptime = function (ms) {
        var s = Math.max(0, Math.floor(ms / 1000)), d = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600), m = Math.floor(s % 3600 / 60);
        if (d) { return d + " d " + h + " h"; }
        if (h) { return h + " h " + m + " min"; }
        return m ? m + " min" : s + " s";
    };
    // what the hover text of a row says
    CW.detail = function (r, now) {
        var text = r.started && now ? "Up " + CW.uptime(now - r.started) : r.status;
        if (r.kind === "unhealthy") { text += " (unhealthy)"; } else if (r.kind === "restarting" || r.kind === "paused") { text += " (" + r.kind + ")"; }
        return r.name + (text ? " - " + text : "") + (r.pinned ? " - pinned" : "") + (r.update ? " - image update available" : "");
    };

    // "repo:tag" the way Container Manager's image list writes it; a bare name is :latest, a digest is dropped, and Docker Hub's own
    // address (docker.io, index.docker.io, registry-1.docker.io, registry.hub.docker.com, with or without library/) is dropped because the image list leaves it off while the container list keeps it; other registries (ghcr.io, a LAN registry) are written with their host in both lists
    CW.imageKey = function (ref) {
        ref = String(ref || "").replace(/@.*$/, "").replace(/^(?:(?:[a-z0-9-]+\.)?docker\.io|registry\.hub\.docker\.com)\/(?:library\/)?/i, "");
        return ref && !/:[^\/]*$/.test(ref) ? ref + ":latest" : ref;
    };
    // the set of image keys Container Manager says have an update (Image list: upgradable)
    CW.upgradable = function (images) {
        var set = {};
        (images || []).forEach(function (im) {
            if (im && im.upgradable === true) { (im.tags || []).forEach(function (t) { set[CW.imageKey(im.repository + ":" + t)] = true; }); }
        });
        return set;
    };
    // containers (Container list), resources (Resource get) and images (Image list) to what the card shows: out.rows are the listed containers
    CW.summarize = function (containers, resources, prefs, hist, now, images) {
        prefs = CW.prefs(prefs); hist = hist || {}; out_now = now || Date.now();
        var out_now, use = {}, byName = {}, out = {total: 0, running: 0, stopped: 0, problems: 0, hot: 0, updates: 0, attention: [], hotRows: [], updateRows: [], busiest: [], rows: [], names: []}, upg = CW.upgradable(images), upImages = {};
        (resources || []).forEach(function (r) {
            if (r && r.name) { use[r.name] = r; }
            if (r && r.memoryPercent > 0 && r.memory > 0) { out.totalMem = Math.max(out.totalMem || 0, r.memory / (r.memoryPercent / 100)); }   // the NAS's RAM, as the percent implies
        });
        (containers || []).forEach(function (c) {
            var kind = CW.classify(c), tone = CW.tone(kind), row = {name: String(c.name || ""), kind: kind, tone: tone, status: String(c.up_status || "")};
            out.names.push(row.name); byName[row.name] = row;
            var u = use[row.name], st = Date.parse(c.State && c.State.StartedAt);
            if (kind === "running" || kind === "unhealthy" || kind === "paused") { row.started = st > 0 ? st : 0; }
            if (u && (kind === "running" || kind === "unhealthy")) {
                row.cpu = Number(u.cpu) || 0; row.memory = Number(u.memory) || 0; row.memPct = Number(u.memoryPercent) || 0;
                row.cpuLevel = CW.level(row.cpu, prefs.cpuWarn, prefs.cpuHigh); row.memLevel = CW.level(row.memory / 1048576, prefs.memWarn, prefs.memHigh);
                row.hot = row.cpuLevel === "high" || row.memLevel === "high";
                row.cpuHist = (hist[row.name] || {}).cpu || [];
            }
            row.pinned = prefs.pinned.indexOf(row.name) >= 0;
            if (prefs.hidden.indexOf(row.name) >= 0) { row.hidden = true; return; }   // gone from the card entirely
            if (prefs.muted.indexOf(row.name) >= 0) {   // never an alert and not counted; a running one is still listed by usage
                row.muted = true; row.hot = false;
                if (row.cpu !== undefined) { row.cpuLevel = row.memLevel = "ok"; if (!row.pinned) { out.busiest.push(row); } }
                return;
            }
            out.total++;
            if (kind === "running" || kind === "unhealthy") {
                out.running++;
                if (upg[CW.imageKey(c.image)]) { row.update = true; upImages[CW.imageKey(c.image)] = true; }   // an update counts once per image, as Container Manager counts it
            }
            if (tone === "bad") { out.problems++; } else if (tone === "warn") { out.stopped++; }
            if (tone === "ok" && row.hot) { out.hot++; }
            if (row.pinned) { return; }
            if (tone !== "ok") { out.attention.push(row); } else if (row.hot) { out.hotRows.push(row); } else if (row.update) { out.updateRows.push(row); } else if (row.cpu !== undefined) { out.busiest.push(row); }
        });
        var rank = {bad: 0, warn: 1, ok: 2};
        out.names.sort(function (a, b) { return a.localeCompare(b); });
        out.attention.sort(function (a, b) { return rank[a.tone] - rank[b.tone] || a.name.localeCompare(b.name); });
        out.hotRows.sort(prefs.sort === "name" ? CW.comparator("cpu", "desc", out_now) : CW.comparator(prefs.sort, prefs.dir, out_now));   // by name, the hot ones go by CPU
        out.updateRows.sort(function (a, b) { return a.name.localeCompare(b.name); });
        out.updates = Object.keys(upImages).length;
        // images no container uses, running or stopped, muted or hidden (by name or by image id): what could be removed to free space.
        // Images share layers, so the size is the most it could free, not what it will.
        var usedKey = {}, usedId = {};
        (containers || []).forEach(function (c) { usedKey[CW.imageKey(c.image)] = true; usedKey[CW.imageKey(c.Image)] = true; if (c.ImageID) { usedId[c.ImageID] = true; } });
        out.unused = 0; out.unusedBytes = 0;
        (images || []).forEach(function (im) {
            if (!im || usedId[im.id] || (im.tags || []).some(function (t) { return usedKey[CW.imageKey(im.repository + ":" + t)]; })) { return; }
            out.unused++; out.unusedBytes += im.virtual_size || im.size || 0;
        });
        out.busiest.sort(CW.comparator(prefs.sort, prefs.dir, out_now));
        // pinned ones first, in the order they were pinned, whatever they are doing; then what needs attention; then what runs hot; then the ones with an image update; then the busiest
        prefs.pinned.forEach(function (n) { if (byName[n]) { out.rows.push(byName[n]); } });
        out.rows = out.rows.concat(out.attention, out.hotRows, out.updateRows, out.busiest).slice(0, CW.ROWS);
        out.tone = out.problems ? "bad" : (out.stopped || out.hot ? "warn" : "ok");
        out.now = out_now;
        return out;
    };
    CW.headline = function (s) {
        if (!s.total) { return "No containers"; }
        if (s.problems) { return s.problems + (s.problems === 1 ? " container needs" : " containers need") + " attention"; }
        if (s.stopped || s.hot) { return [s.running + " running"].concat(s.stopped ? [s.stopped + " stopped"] : [], s.hot ? [s.hot + " high usage"] : []).join(", "); }
        return "All " + s.total + " running";
    };
    // the blue note beside the headline: an update is not a problem, so the status color stays as it is
    CW.updateText = function (s) { return s && s.updates ? "\u2191 " + s.updates + (s.updates === 1 ? " update" : " updates") : ""; };
    // the gray note beside the update note: unused images and the most their removal could free
    CW.unusedText = function (s) { return s && s.unused ? s.unused + " unused \u00b7 " + CW.memory(s.unusedBytes) : ""; };
    CW.memory = function (bytes) {
        var mb = bytes / 1048576;
        return mb >= 1024 ? (mb / 1024).toFixed(1) + " GB" : Math.round(mb) + " MB";
    };
    CW.cpu = function (v) { return (v >= 10 ? Math.round(v) : v.toFixed(1)) + "%"; };

    // ---- reading Container Manager ---------------------------------------------------------------------------------------
    function api(name, method, extra) {
        var body = new URLSearchParams(Object.assign({api: name, method: method, version: "1"}, extra || {}));
        return fetch("/webapi/entry.cgi", {
            method: "POST", credentials: "same-origin",
            headers: {"X-SYNO-TOKEN": _S("SynoToken"), "Content-Type": "application/x-www-form-urlencoded"}, body: body
        }).then(function (r) { return r.json(); }).then(function (j) {
            if (!j || j.success !== true) { throw new Error(name + " " + method + " failed"); }
            return j.data || {};
        });
    }
    // Resource get reports the cgroup's raw usage, which counts the page cache: a container that reads large files (a media
    // server) shows many GB while holding a few hundred MB. Container stats has the cgroup's breakdown; usage less the
    // inactive file cache is what "docker stats" and Container Manager show, so that replaces it when the stats are there.
    CW.workingSet = function (st) {
        var m = st && st.memory_stats, u = m && Number(m.usage);
        if (!(u > 0)) { return null; }
        var f = m.stats && (Number(m.stats.total_inactive_file) || Number(m.stats.inactive_file)) || 0;
        return Math.max(0, u - Math.min(f, u));
    };
    // resources: Resource get's rows; containers: the list (for the ids); stats: Container stats keyed by container id
    CW.adjust = function (resources, containers, stats) {
        var id = {};
        (containers || []).forEach(function (c) { if (c && c.name && c.id) { id[c.name] = c.id; } });
        return (resources || []).map(function (r) {
            var w = r && stats ? CW.workingSet(stats[id[r.name]]) : null;
            if (w === null) { return r; }
            var o = Object.assign({}, r);
            o.memoryPercent = r.memory > 0 && r.memoryPercent > 0 ? r.memoryPercent * w / r.memory : r.memoryPercent;
            o.memory = w;
            return o;
        });
    };
    CW.load = function (prefs) {
        return api("SYNO.Docker.Container", "list", {limit: "-1", offset: "0", type: "all"}).then(function (list) {
            return Promise.all([
                api("SYNO.Docker.Container.Resource", "get").catch(function () { return {}; }),
                api("SYNO.Docker.Container", "stats").catch(function () { return {}; }),
                api("SYNO.Docker.Image", "list", {limit: "-1", offset: "0"}).catch(function () { return {}; })
            ]).then(function (got) {
                var resources = CW.adjust(got[0].resources, list.containers, got[1]);
                CW.record(resources);
                return CW.summarize(list.containers, resources, prefs, CW.hist, undefined, got[2].images);
            });
        });
    };

    // ---- drawing ------------------------------------------------------------------------------------------------------
    var TONES = {
        bad: {bg: "rgba(229,72,77,.14)", fg: "#b42318", dot: "#e5484d"},
        warn: {bg: "rgba(240,173,46,.18)", fg: "#8a5a00", dot: "#f0ad2e"},
        ok: {bg: "rgba(58,197,105,.14)", fg: "#1d7a45", dot: "#3ac569"}
    };
    CW.TONES = TONES;
    var UPDATE = "#2f7de1";
    function esc(t) { return String(t).replace(/[&<>"']/g, function (ch) { return {"&": "&amp;", "<": "&lt;", ">": "&gt;", "\"": "&quot;", "'": "&#39;"}[ch]; }); }
    var ROW = "display:flex;align-items:center;gap:8px;height:22px;font-size:12px;white-space:nowrap;";
    var GEAR = "<span data-act=\"settings\" ext:qtip=\"Customize Widget\" style=\"flex:none;margin-left:auto;padding:0 2px;font-size:15px;opacity:.7;cursor:pointer;\">&#9881;</span>";
    // a small line of the last readings; the line takes the color of the latest level, and the watermarks are drawn when in range
    var LEVEL_TONE = {ok: "ok", warn: "warn", high: "bad"}, SPARK_W = 56, SPARK_H = 14;
    CW.spark = function (values, floor, level, warn, high) {
        var v = (values || []).slice(-CW.HISTORY);
        if (v.length < 2) { return "<span style=\"flex:none;width:" + SPARK_W + "px;\"></span>"; }
        var max = Math.max.apply(null, v.concat([floor])) * 1.15, pts = [];
        v.forEach(function (x, i) { pts.push((i * (SPARK_W - 2) / (v.length - 1) + 1).toFixed(1) + "," + (SPARK_H - 1 - (Math.min(x, max) / max) * (SPARK_H - 2)).toFixed(1)); });
        var marks = "";
        [[warn, "#f0ad2e"], [high, "#e5484d"]].forEach(function (m) {
            if (m[0] <= max) { var y = (SPARK_H - 1 - (m[0] / max) * (SPARK_H - 2)).toFixed(1); marks += "<line x1=\"0\" x2=\"" + SPARK_W + "\" y1=\"" + y + "\" y2=\"" + y + "\" stroke=\"" + m[1] + "\" stroke-width=\".7\" stroke-dasharray=\"2 2\" opacity=\".7\"/>"; }
        });
        return "<svg class=\"cw-spark\" width=\"" + SPARK_W + "\" height=\"" + SPARK_H + "\" viewBox=\"0 0 " + SPARK_W + " " + SPARK_H + "\" style=\"flex:none;\">" + marks +
            "<polyline points=\"" + pts.join(" ") + "\" fill=\"none\" stroke=\"" + TONES[LEVEL_TONE[level]].dot + "\" stroke-width=\"1.4\" stroke-linejoin=\"round\" stroke-linecap=\"round\"/></svg>";
    };
    var NUM = "flex:none;font-family:Monaco,Consolas,monospace;font-size:11px;text-align:right;";
    function rowHtml(r, p, now) {
        p = p || CW.prefs(null);
        var rt = TONES[r.tone];
        var dot = "<span style=\"flex:none;width:7px;height:7px;border-radius:50%;background:" + (r.hot ? TONES.bad.dot : rt.dot) + ";\"></span>";
        var up = r.update ? "<span ext:qtip=\"Image update available\" style=\"flex:none;color:" + UPDATE + ";font-weight:bold;\">&#8593;</span>" : "";
        var name = "<span style=\"flex:1;min-width:0;overflow:hidden;text-overflow:ellipsis;\">" + esc(r.name) + "</span>";
        var tail;
        if (r.cpu !== undefined) {
            var fg = function (level) { return level === "ok" ? "opacity:.8;" : "font-weight:bold;color:" + TONES[LEVEL_TONE[level]].dot + ";"; };
            tail = CW.spark(r.cpuHist, 5, r.cpuLevel, p.cpuWarn, p.cpuHigh) + "<span style=\"" + NUM + "width:34px;" + fg(r.cpuLevel) + "\">" + esc(CW.cpu(r.cpu)) + "</span>" +
                "<span style=\"" + NUM + "width:56px;" + fg(r.memLevel) + "\">" + esc(CW.memory(r.memory)) + "</span>";
        } else { tail = "<span style=\"flex:none;color:" + rt.fg + ";\">" + esc(r.kind) + "</span>"; }
        // a pinned row is set in: a soft background and an accent bar on its left edge, so the graphs keep their room
        var inset = r.pinned ? "margin:0 -5px;padding:0 5px;border-radius:4px;background:rgba(128,150,255,.2);box-shadow:inset 3px 0 0 rgba(128,160,255,.95);" : "";
        return "<div ext:qtip=\"" + esc(CW.detail(r, now)) + "\" style=\"" + ROW.replace("gap:8px", "gap:6px") + inset + "\">" + dot + up + name + tail + "</div>";
    }
    CW.render = function (s, compact, error, prefs) {
        var head = "display:flex;align-items:center;gap:8px;height:28px;padding:0 10px;border-radius:6px;font-size:13px;cursor:pointer;", open = " ext:qtip=\"Open Container Manager\"";
        if (error) {
            return "<div style=\"" + head + "background:rgba(128,128,128,.14);\"" + open + ">" + esc(error) + "</div>";
        }
        if (!s) { return "<div style=\"" + head + "cursor:default;\"></div>"; }
        var t = TONES[s.tone];
        var html = "<div style=\"" + head + "background:" + t.bg + ";color:" + t.fg + ";\">" +
            "<span" + open + " style=\"flex:none;width:9px;height:9px;border-radius:50%;background:" + t.dot + ";\"></span><b" + open + ">" + esc(CW.headline(s)) + "</b>" +
            (s.updates ? "<span ext:qtip=\"Image updates available in Container Manager\" style=\"flex:none;color:" + UPDATE + ";font-weight:bold;\">" + esc(CW.updateText(s)) + "</span>" : "") +
            (s.unused ? "<span ext:qtip=\"" + esc(s.unused + (s.unused === 1 ? " image is" : " images are") + " not used by any container: up to " + CW.memory(s.unusedBytes) + " could be freed (images share layers, so the real figure is lower). Remove them on Container Manager's Image page.") + "\" style=\"flex:none;opacity:.7;\">" + esc(CW.unusedText(s)) + "</span>" : "") + GEAR + "</div>";
        if (compact) { return html; }
        var pr = CW.prefs(prefs);
        return html + "<div style=\"margin-top:6px;\">" + s.rows.map(function (r) { return rowHtml(r, pr, s.now); }).join("") + "</div>";
    };

    // ---- the settings dialog body ---------------------------------------------------------------------------------------
    // A track in three zones for a pair of watermarks: green up to the amber one, amber up to the red one, red above
    CW.trackBg = function (warn, high, max) {
        max = max || 100;
        var w = Math.min(100, warn / max * 100).toFixed(1).replace(/\.0$/, ""), h = Math.min(100, high / max * 100).toFixed(1).replace(/\.0$/, "");
        return "linear-gradient(to right,#3ac569 0," + w + "%,#f0ad2e " + w + "%," + h + "%,#e5484d " + h + "%,#e5484d 100%)";
    };
    // the slider range of memory: the NAS's RAM in whole GB, in MB (16 GB until it is known)
    CW.memMax = function (totalBytes) { return totalBytes > 0 ? Math.max(1, Math.ceil(totalBytes / 1073741824)) * 1024 : 16384; };
    // keeps the two handles in order, redraws the zones and the typed figures; the handle just moved wins
    CW.syncSliders = function (root, moved, typing) {
        ["cpu", "mem"].forEach(function (m) {
            var lo = root.querySelector("input[data-th=" + m + "Warn]"), hi = root.querySelector("input[data-th=" + m + "High]");
            if (!lo || !hi) { return; }
            var top = Number(lo.getAttribute("data-max")) || 100;
            lo.max = hi.max = Math.max(top, Number(lo.value), Number(hi.value));   // a typed figure beyond the range stretches it
            if (Number(lo.value) > Number(hi.value)) { if (moved === lo) { lo.value = hi.value; } else { hi.value = lo.value; } }
            var track = root.querySelector("[data-track=" + m + "]");
            if (track) { track.style.background = CW.trackBg(Number(lo.value), Number(hi.value), Number(lo.max)); }
            [lo, hi].forEach(function (sl) {
                var num = root.querySelector("input[data-num=" + sl.getAttribute("data-th") + "]");
                if (num && num !== typing) { num.value = sl.value; }
            });
        });
    };
    // sets the sort direction in the control: the hidden value and every arrow (only the active segment shows its arrow)
    CW.setSortDir = function (root, dir) {
        var hidden = root.querySelector("input[data-sortdir]");
        if (hidden) { hidden.value = dir; }
        Array.prototype.forEach.call(root.querySelectorAll(".cw-arrow"), function (a) { a.innerHTML = dir === "asc" ? "&#9650;" : "&#9660;"; });
    };
    // a click on a sort segment: the active one reverses, another one is picked in its natural direction. Returns true when it only
    // reversed (no change event follows then, so the caller saves).
    CW.clickSort = function (root, radio) {
        var hidden = root.querySelector("input[data-sortdir]");
        if (radio.checked) { CW.setSortDir(root, hidden.value === "asc" ? "desc" : "asc"); return true; }
        CW.setSortDir(root, CW.SORT_DIR[radio.value]); return false;
    };
    // the pin limit: with all five rows pinned, the other Pin boxes are off
    CW.limitPins = function (root) {
        var boxes = Array.prototype.slice.call(root.querySelectorAll("input[data-pin]")), n = boxes.filter(function (b) { return b.checked; }).length;
        boxes.forEach(function (b) { b.disabled = !b.checked && n >= CW.ROWS; b.title = b.disabled ? "The card has " + CW.ROWS + " rows, all pinned. Unpin one first." : ""; });
    };
    var DLG_CSS = ".cw-dlg{--cw-accent:#4f8cff;padding:14px 16px 16px;font-size:12.5px;line-height:1.35}" +
        ".cw-dlg .cw-sec{background:rgba(128,128,128,.1);border:1px solid rgba(128,128,128,.22);border-radius:10px;padding:10px 12px;margin-bottom:12px}" +
        ".cw-dlg h4{margin:0 0 8px;font-size:11px;font-weight:600;letter-spacing:.06em;text-transform:uppercase;opacity:.7}" +
        ".cw-dlg .cw-seg{display:flex;background:rgba(128,128,128,.18);border-radius:8px;padding:2px}" +
        ".cw-dlg .cw-seg label{flex:1;text-align:center;padding:5px 0;border-radius:6px;cursor:pointer;opacity:.8}" +
        ".cw-dlg .cw-seg input{position:absolute;opacity:0;pointer-events:none}" +
        ".cw-dlg .cw-seg input:checked+span{background:var(--cw-accent);color:#fff;box-shadow:0 1px 3px rgba(0,0,0,.35)}" +
        ".cw-dlg .cw-seg span{display:block;padding:5px 0;border-radius:6px;opacity:1;cursor:pointer}" +
        ".cw-dlg .cw-arrow{display:none;margin-left:6px;font-size:9px;vertical-align:1px}" +
        ".cw-dlg .cw-seg input:checked+span .cw-arrow{display:inline}" +
        ".cw-dlg .cw-seg label{padding:0}" +
        ".cw-dlg .cw-row{display:flex;align-items:center;gap:10px;margin-top:8px}" +
        ".cw-dlg .cw-row b{width:58px;font-weight:600}" +
        ".cw-dlg .cw-range{position:relative;flex:1;height:22px}" +
        ".cw-dlg .cw-track{position:absolute;left:0;right:0;top:9px;height:5px;border-radius:3px}" +
        ".cw-dlg .cw-range input{position:absolute;left:0;top:0;width:100%;height:22px;margin:0;background:none;pointer-events:none;-webkit-appearance:none;appearance:none}" +
        ".cw-dlg .cw-range input::-webkit-slider-runnable-track{background:none;height:22px}" +
        ".cw-dlg .cw-range input::-moz-range-track{background:none}" +
        ".cw-dlg .cw-range input::-webkit-slider-thumb{pointer-events:auto;-webkit-appearance:none;width:14px;height:14px;margin-top:4px;border-radius:50%;background:#fff;border:2px solid var(--cw-thumb,#888);box-shadow:0 1px 3px rgba(0,0,0,.45);cursor:pointer}" +
        ".cw-dlg .cw-range input::-moz-range-thumb{pointer-events:auto;width:10px;height:10px;border-radius:50%;background:#fff;border:2px solid var(--cw-thumb,#888);cursor:pointer}" +
        ".cw-dlg .cw-range input[data-th$=Warn]{--cw-thumb:#f0ad2e}.cw-dlg .cw-range input[data-th$=High]{--cw-thumb:#e5484d}" +
        ".cw-dlg .cw-fig{display:flex;align-items:center;gap:4px;font-size:11.5px}" +
        ".cw-dlg .cw-fig input{width:54px;padding:2px 4px;border-radius:5px;border:1.5px solid;background:rgba(128,128,128,.12);color:inherit;font:inherit;font-family:Monaco,Consolas,monospace;text-align:right}" +
        ".cw-dlg .cw-fig input[data-num$=Warn]{border-color:#f0ad2e}.cw-dlg .cw-fig input[data-num$=High]{border-color:#e5484d}" +
        ".cw-dlg .cw-fig i{font-style:normal;opacity:.6;width:18px}" +
        ".cw-dlg .cw-reset{border:0;background:none;color:var(--cw-accent);cursor:pointer;font-size:11.5px;padding:0 2px}" +
        ".cw-dlg td input[type=checkbox]:disabled{opacity:.35;cursor:not-allowed}" +
        ".cw-dlg .cw-note{margin:6px 0 0;opacity:.65;font-size:11.5px}" +
        ".cw-dlg .cw-list{max-height:340px;overflow:auto;border-radius:6px}" +
        ".cw-dlg table{border-collapse:collapse;width:100%;table-layout:fixed}" +
        ".cw-dlg th{position:sticky;top:0;z-index:1;background:var(--cw-bg,#2b2b2b);text-align:center;padding:6px 4px;font-weight:600;border-bottom:2px solid rgba(128,128,128,.5)}" +
        ".cw-dlg th:first-child,.cw-dlg td:first-child{text-align:left;padding-left:6px}" +
        ".cw-dlg td{padding:5px 4px;text-align:center;border-bottom:1px solid rgba(128,128,128,.2);overflow:hidden;text-overflow:ellipsis;white-space:nowrap}" +
        ".cw-dlg tbody tr:hover{background:rgba(128,150,255,.12)}" +
        ".cw-dlg td input[type=checkbox]{width:15px;height:15px;margin:0;accent-color:var(--cw-accent);cursor:pointer}";
    CW.settingsHtml = function (names, prefs, totalMem) {
        prefs = CW.prefs(prefs);
        var sorts = Object.keys(CW.SORTS).map(function (k) {
            return "<label title=\"Sort by " + esc(CW.SORTS[k].toLowerCase()) + ". Click it again to reverse.\"><input type=\"radio\" name=\"cw-sort\" value=\"" + k + "\"" + (prefs.sort === k ? " checked" : "") + "><span>" + esc(CW.SORTS[k]) +
                "<b class=\"cw-arrow\">" + (prefs.dir === "asc" ? "&#9650;" : "&#9660;") + "</b></span></label>";
        }).join("") + "<input type=\"hidden\" data-sortdir value=\"" + prefs.dir + "\">";
        var max = { cpu: 100, mem: CW.memMax(totalMem) }, unit = { cpu: "%", mem: " MB" };
        var slider = function (label, m) {
            var step = 1;
            return "<div class=\"cw-row\"><b>" + label + "</b><div class=\"cw-range\"><div class=\"cw-track\" data-track=\"" + m + "\" style=\"background:" + CW.trackBg(prefs[m + "Warn"], prefs[m + "High"], max[m]) + "\"></div>" +
                "<input type=\"range\" min=\"1\" max=\"" + max[m] + "\" step=\"" + step + "\" data-max=\"" + max[m] + "\" data-th=\"" + m + "Warn\" value=\"" + prefs[m + "Warn"] + "\" title=\"Amber from here\">" +
                "<input type=\"range\" min=\"1\" max=\"" + max[m] + "\" step=\"" + step + "\" data-max=\"" + max[m] + "\" data-th=\"" + m + "High\" value=\"" + prefs[m + "High"] + "\" title=\"Red from here\"></div>" +
                "<div class=\"cw-fig\"><input type=\"number\" min=\"1\" data-num=\"" + m + "Warn\" value=\"" + prefs[m + "Warn"] + "\" title=\"Amber from here\"><input type=\"number\" min=\"1\" data-num=\"" + m + "High\" value=\"" + prefs[m + "High"] + "\" title=\"Red from here\">" +
                "<i>" + unit[m].trim() + "</i><button type=\"button\" class=\"cw-reset\" data-reset=\"" + m + "\" title=\"Back to " + CW.DEFAULTS[m + "Warn"] + " and " + CW.DEFAULTS[m + "High"] + unit[m] + "\">Reset</button></div></div>";
        };
        var box = function (kind, n, on) { return "<td><input type=\"checkbox\" data-" + kind + "=\"" + esc(n) + "\"" + (on ? " checked" : "") + "></td>"; };
        var rows = names.map(function (n) {
            return "<tr><td title=\"" + esc(n) + "\">" + esc(n) + "</td>" + box("pin", n, prefs.pinned.indexOf(n) >= 0) + box("mute", n, prefs.muted.indexOf(n) >= 0) + box("hide", n, prefs.hidden.indexOf(n) >= 0) + "</tr>";
        }).join("");
        return "<div class=\"cw-dlg\"><style>" + DLG_CSS + "</style>" +
            "<div class=\"cw-sec\"><h4>Sort</h4><div class=\"cw-seg\">" + sorts + "</div></div>" +
            "<div class=\"cw-sec\"><h4>Highlight when usage passes</h4>" + slider("CPU", "cpu") + slider("Memory", "mem") +
            "<p class=\"cw-note\">CPU in percent of the NAS, memory in MB. Drag a handle or type a figure. <span style=\"color:#c98a00\">Amber</span> first, then <span style=\"color:#e5484d\">red</span>: a container past red is listed and counted as high usage.</p></div>" +
            "<div class=\"cw-sec\"><div class=\"cw-list\"><table><colgroup><col><col style=\"width:56px\"><col style=\"width:56px\"><col style=\"width:56px\"></colgroup>" +
            "<thead><tr><th>Container</th><th title=\"Pin: always gets a row at the top of the card, whatever it is doing (up to " + CW.ROWS + ").\">Pin</th>" +
            "<th title=\"Mute: never raises an alert and is not counted, for one you stopped on purpose. A running one is still listed by usage.\">Mute</th><th title=\"Hide: never shown on the card and not counted.\">Hide</th></tr></thead><tbody>" + rows + "</tbody></table></div>" +
            "</div></div>";
    };
    // what the dialog's controls say, as prefs (order of pins kept as they were, new pins last)
    CW.readSettings = function (root, before) {
        var q = function (sel) { return Array.prototype.slice.call(root.querySelectorAll(sel)); };
        var checked = q("input[data-pin]:checked").map(function (e) { return e.getAttribute("data-pin"); });
        var old = CW.prefs(before).pinned;
        var pinned = old.filter(function (n) { return checked.indexOf(n) >= 0; }).concat(checked.filter(function (n) { return old.indexOf(n) < 0; }));
        var sort = (q("input[name=cw-sort]:checked")[0] || {}).value, dirEl = q("input[data-sortdir]")[0];
        var out = {sort: sort, dir: dirEl && dirEl.value, pinned: pinned, muted: q("input[data-mute]:checked").map(function (e) { return e.getAttribute("data-mute"); }),
            hidden: q("input[data-hide]:checked").map(function (e) { return e.getAttribute("data-hide"); })};
        q("input[data-th]").forEach(function (e) { out[e.getAttribute("data-th")] = e.value; });
        return CW.prefs(out);
    };
})();

// ---- the card in DSM's widget box -------------------------------------------------------------------------------------
// The host (DSM's Widgets/MainVue.js) renders a 318 px card: 172 px high expanded, 84 px collapsed (it calls doExpand and
// doCollapse), and calls onActivate/onDeactivate, though not reliably, so rendering also starts the polling (idempotent).
if (typeof Ext !== "undefined" && Ext.define) {
    Ext.define("SYNO.SDS.ContainerWidget.Widget", {
        extend: "Ext.Panel",
        minimizable: true,
        WIDTH: 296, HEIGHT: 172, COMPACT: 84, POLL: 10000,

        constructor: function (config) {
            this.timer = null; this.summary = null; this.error = ""; this.compact = false;
            this.callParent([Ext.apply({
                layout: "fit", border: false, defaults: {border: false},
                items: [{
                    itemId: "body", width: this.WIDTH, height: this.HEIGHT, border: false,
                    bodyStyle: "padding:6px 11px 8px 11px;font-family:Helvetica,Arial,sans-serif;background:transparent;",
                    html: window.ContainerWidget.render(null, false)
                }],
                listeners: {scope: this, render: {fn: this.onWidgetRender, single: true}}
            }, config)]);
            // the taskbar button for the minimized card; without the class the card could not be brought back
            if (SYNO.SDS.ContainerWidget.MiniWidget) { this.toggleButtonCls = SYNO.SDS.ContainerWidget.MiniWidget; } else { this.minimizable = false; }
        },

        // NOT named onRender: that is an Ext.Component template method, and replacing it leaves the panel without an element
        onWidgetRender: function () {
            var el = this.body || this.getEl();
            if (el) {
                el.on("click", function (e) {
                    if (e.getTarget("[data-act=settings]")) { this.openSettings(); }
                    else { SYNO.SDS.AppLaunch("SYNO.SDS.ContainerManager.Application"); }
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
            var self = this, CW = window.ContainerWidget;
            CW.load(this.getPrefs()).then(function (s) { self.summary = s; self.error = ""; self.paint(); }, function () {
                self.summary = null; self.error = "Container Manager is not available"; self.paint();
            });
        },
        // the person's choices, kept in their DSM user settings (so they follow them to every browser)
        getPrefs: function () {
            try { return window.ContainerWidget.prefs(SYNO.SDS.UserSettings.getProperty("ContainerWidget", "prefs")); }
            catch (e) { return window.ContainerWidget.prefs(null); }
        },
        savePrefs: function (prefs) {
            try { SYNO.SDS.UserSettings.setProperty("ContainerWidget", "prefs", prefs); } catch (e) { /* not saved this time */ }
            this.refresh();
        },
        openSettings: function () {
            var self = this, CW = window.ContainerWidget;
            if (this.dialog && !this.dialog.isDestroyed) { this.dialog.toFront(); return; }
            var names = (this.summary && this.summary.names) || [];
            this.dialog = new (SYNO.SDS.ModalWindow || Ext.Window)({
                title: "Containers Widget", width: 460, closable: true, resizable: false, constrain: true, autoHeight: true,
                html: CW.settingsHtml(names, this.getPrefs(), this.summary && this.summary.totalMem),
                listeners: {afterrender: function (w) {
                    var root = w.body.dom, bg = "";
                    for (var el = root; el && !bg; el = el.parentElement) { var c = getComputedStyle(el).backgroundColor; if (c && c !== "transparent" && !/rgba\(.*,\s*0\)$/.test(c)) { bg = c; } }
                    if (bg) { root.firstChild.style.setProperty("--cw-bg", bg); }   // the sticky header must hide what scrolls under it
                    CW.syncSliders(root, null); CW.limitPins(root);
                    root.addEventListener("input", function (e) {
                        var t = e.target, th = t && t.getAttribute && t.getAttribute("data-th"), num = t && t.getAttribute && t.getAttribute("data-num");
                        if (th) { CW.syncSliders(root, t); }
                        else if (num) {   // a typed figure moves its handle (when it is a number)
                            var sl = root.querySelector("input[data-th=" + num + "]");
                            if (sl && t.value !== "" && !isNaN(Number(t.value))) { sl.max = Math.max(Number(sl.max), Number(t.value)); sl.value = t.value; CW.syncSliders(root, sl, t); }
                            clearTimeout(self.typeTimer);   // a typed figure is saved after a short pause, not only when the field is left
                            self.typeTimer = setTimeout(function () { if (!w.isDestroyed) { self.savePrefs(CW.readSettings(root, self.getPrefs())); } }, 600);
                        }
                    });
                    root.addEventListener("click", function (e) {
                        var seg = e.target && e.target.closest && e.target.closest(".cw-seg label");
                        if (seg && e.target.tagName !== "INPUT") {   // the label's own click on its radio follows; only the first is handled
                            var radio = seg.querySelector("input[type=radio]");
                            if (CW.clickSort(root, radio)) { self.savePrefs(CW.readSettings(root, self.getPrefs())); }
                            return;
                        }
                        // Reset: this metric's two handles back to the defaults
                        var m = e.target && e.target.getAttribute && e.target.getAttribute("data-reset");
                        if (!m) { return; }
                        var lo = root.querySelector("input[data-th=" + m + "Warn]"), hi = root.querySelector("input[data-th=" + m + "High]");
                        lo.value = CW.DEFAULTS[m + "Warn"]; hi.value = CW.DEFAULTS[m + "High"]; CW.syncSliders(root, null);
                        lo.dispatchEvent(new Event("change", {bubbles: true}));
                    });
                    w.body.dom.addEventListener("change", function (e) {
                        var t = e.target;
                        if (t && t.getAttribute && t.getAttribute("data-hide") && t.checked) {   // hiding wins over pinning
                            Array.prototype.forEach.call(w.body.dom.querySelectorAll("input[data-pin]"), function (x) { if (x.getAttribute("data-pin") === t.getAttribute("data-hide")) { x.checked = false; } });
                        }
                        CW.limitPins(w.body.dom);
                        self.savePrefs(CW.readSettings(w.body.dom, self.getPrefs()));
                    });
                }}
            });
            this.dialog.show();
        },
        paint: function () {
            var body = this.getComponent("body"), CW = window.ContainerWidget;
            if (this.isDestroyed || !body || !body.body) { return; }
            body.body.update(CW.render(this.summary, this.compact, this.error, this.getPrefs()));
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
            SYNO.SDS.ContainerWidget.Widget.superclass.destroy.call(this);
        }
    });

    // The minimized card's button on the taskbar: the package icon with a dot in the status color.
    if (SYNO.SDS && SYNO.SDS._SystemTray && SYNO.SDS._SystemTray.Component) {
        Ext.define("SYNO.SDS.ContainerWidget.MiniWidget", {
            extend: "SYNO.SDS._SystemTray.Component",
            ICON: "/webman/3rdparty/container-manager-widget/images/container-manager-widget-64.png",
            constructor: function (config) { Ext.apply(config, {width: 32, height: 32}); this.callParent(arguments); },
            afterRender: function () {
                this.callParent(arguments);
                var panel = this.instance && this.instance.panel;
                this.setStatus(panel ? panel.summary : null);
            },
            setStatus: function (s) {
                if (this.isDestroyed || !this.rendered) { return; }
                var CW = window.ContainerWidget, tip = "Containers", dot = "";
                if (s) {
                    tip += " - " + CW.headline(s) + (s.updates ? ", " + s.updates + (s.updates === 1 ? " image update" : " image updates") + " available" : "") + (s.unused ? ", " + s.unused + (s.unused === 1 ? " unused image" : " unused images") : "");
                    dot = "<span style=\"position:absolute;right:2px;bottom:3px;width:9px;height:9px;border-radius:50%;background:" + CW.TONES[s.tone].dot +
                        ";box-shadow:0 0 0 1.5px rgba(0,0,0,.4);\"></span>";
                }
                this.update("<div style=\"position:relative;width:32px;height:32px;cursor:pointer;background:url(" + this.ICON + ") center / 28px no-repeat;\">" + dot + "</div>");
                this.getEl().set({"ext:qtip": Ext.util.Format.htmlEncode(tip)});
            }
        });
    }
}
