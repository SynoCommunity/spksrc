'use strict';
(function () {
  var BASE = location.pathname.replace(/[^/]*$/, '');               // /custom-shortcuts/
  var SIZES = [16, 24, 32, 48, 64, 72, 256];
  var hash = new URLSearchParams(location.hash.slice(1));
  var token = hash.get('t') || '';
  if (token) history.replaceState(null, '', location.pathname);       // keep the token out of the address bar
  var $ = function (id) { return document.getElementById(id); };
  // the DSM desktop passes its language in the address (l=fre); text the window shows comes from lang/<code>.js
  I18N.use(hash.get('l') || 'enu'); I18N.apply();
  var T = I18N.t, TN = I18N.tn;
  Rules.translate(T);
  // messages that come from the package's own service in English are shown in the window's language when known
  var KNOWN = { 'same address twice in the file': 'why.twice', 'already exists': 'why.exists',
    'The address leads to a sign-in page, so no title was suggested.': 'note.signin', 'The icon took too long to load.': 'note.slow',
    'No usable icon was found at this address.': 'note.noicon' };
  function local(msg) { return KNOWN[msg] ? T(KNOWN[msg]) : msg; }
  var FAILS = { 401: 'err.401', 403: 'err.403', 503: 'err.503' };
  var state = { items: [], editing: null, icons: null, iconTouched: false, selected: {}, pending: 0, settings: {}, importFile: null };

  function h(tag, props) {
    var el = document.createElement(tag);
    Object.keys(props || {}).forEach(function (k) { if (k === 'text') el.textContent = props[k]; else el.setAttribute(k, props[k]); });
    for (var i = 2; i < arguments.length; i++) if (arguments[i]) el.appendChild(arguments[i]);
    return el;
  }
  // messages live in the status bar; ordinary ones fade after a while, errors stay until the next message
  var sayTimer = null;
  function say(msg, isError) {
    var s = $('status'); clearTimeout(sayTimer);
    s.hidden = !msg; s.textContent = msg || ''; s.className = isError ? 'error' : ''; s.title = msg || '';
    if (msg && !isError) sayTimer = setTimeout(function () { s.hidden = true; s.textContent = ''; }, 8000);
  }

  function api(method, path, body) {
    var opts = { method: method, headers: { 'X-SYNO-TOKEN': token }, credentials: 'same-origin' };
    if (body !== undefined) { opts.headers['Content-Type'] = 'application/json'; opts.body = JSON.stringify(body); }
    return fetch(BASE + 'api/' + path, opts).catch(function () { throw new Error(T('err.net')); }).then(function (r) {
      return r.json().catch(function () { return {}; }).then(function (j) {
        if (!r.ok) { var e = new Error(FAILS[r.status] ? T(FAILS[r.status]) : (j.error || ('HTTP ' + r.status))); e.status = r.status; throw e; }
        return j;
      });
    });
  }

  // ---- the DSM menu: changes are saved at once, the menu itself is rebuilt in one step ------------------------------
  // DSM only rebuilds its main menu when a package restarts, and the restart closes this window. So saving a change
  // never restarts anything: it just raises the "not in the menu yet" notice, and the Update menu button restarts the
  // package once for the whole batch. The DSM window around this page does the restart.
  function applyMenu() {
    if (window.parent === window) { return Promise.resolve(true); }       // opened on its own: nothing to ask
    return new Promise(function (resolve) {
      var done = false, timer;
      function finish(ok) { if (done) { return; } done = true; clearTimeout(timer); window.removeEventListener('message', onMsg); resolve(ok); }
      function onMsg(ev) { if (ev.source === window.parent && ev.origin === location.origin && ev.data && ev.data.type === 'custom-shortcuts:applied') { finish(ev.data.ok !== false); } }
      window.addEventListener('message', onMsg);
      timer = setTimeout(function () { finish(false); }, 90000);
      window.parent.postMessage({ type: 'custom-shortcuts:apply' }, location.origin);
    });
  }
  function showPending(n, fresh) {
    state.pending = n;
    $('pending').hidden = n === 0;
    $('pendingText').textContent = TN('pending', n);
    if (window.parent !== window) { try { window.parent.postMessage({ type: 'custom-shortcuts:pending', pending: n, fresh: fresh || [] }, location.origin); } catch (e) { /* no parent */ } }
  }
  function refreshPending() { return api('GET', 'menu').then(function (m) { showPending(m.pending, m.fresh); }).catch(function () {}); }
  $('applyMenu').onclick = function () {
    enable(false); say(T('apply.busy'));
    applyMenu().then(function (ok) {
      enable(true);
      return load().then(refreshPending).catch(function () {}).then(function () {
        say(ok ? '' : T('apply.fail'), !ok);
      });
    });
  };
  // after a stored change: refresh the list and the "not in the menu yet" notice
  function afterChange(done) {
    return load().then(refreshPending).then(function () { if (done) say(done); });
  }

    // put shortcuts on the DSM desktop (the DSM window around this page does it, like "Add to desktop" in the menu)
  function toDesktop(ids) {
    if (window.parent === window) { say(T('desk.open'), true); return; }
    var timer;
    function onMsg(ev) {
      if (ev.source !== window.parent || ev.origin !== location.origin || !ev.data || ev.data.type !== 'custom-shortcuts:desktopped') { return; }
      clearTimeout(timer); window.removeEventListener('message', onMsg);
      var d = ev.data, parts = [];
      if (d.added) { parts.push(TN('desk.added', d.added)); }
      if (d.already) { parts.push(T('desk.already', { n: d.already })); }
      if (d.missing) { parts.push(T('desk.missing', { n: d.missing })); }
      say(d.ok ? (parts.length ? parts.join(T('join')) + T('dot') : T('desk.nothing')) : T('desk.fail'), !d.ok);
    }
    window.addEventListener('message', onMsg);
    timer = setTimeout(function () { window.removeEventListener('message', onMsg); say(T('desk.silent'), true); }, 8000);
    window.parent.postMessage({ type: 'custom-shortcuts:desktop', ids: ids }, location.origin);
  }
  $('toDesktop').onclick = function () { toDesktop(null); };
  $('selDesktop').onclick = function () { toDesktop(selectedIds()); };

  var CONTROLS = ['add', 'import', 'settings', 'filter', 'selAll', 'toDesktop'];
  function enable(on) { CONTROLS.forEach(function (id) { $(id).disabled = !on; }); $('applyMenu').disabled = !on; }

  // ---- the list -------------------------------------------------------------------------------------------------------
  function icon(name) {
    var svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg'), use = document.createElementNS('http://www.w3.org/2000/svg', 'use');
    svg.setAttribute('class', 'ic'); svg.setAttribute('aria-hidden', 'true'); use.setAttribute('href', '#i-' + name); svg.appendChild(use);
    return svg;
  }
  function iconButton(name, label, onclick, cls) {
    var b = h('button', { type: 'button', title: label, 'aria-label': label, 'class': cls || '' }, icon(name));
    b.onclick = onclick; return b;
  }
  function selectedIds() { return state.items.filter(function (it) { return state.selected[it.id]; }).map(function (it) { return it.id; }); }
  var shownItems = [];
  // the selection controls sit in the toolbar and only appear while something is selected
  function renderSelection() {
    var ids = selectedIds(); $('bulk').hidden = ids.length === 0;
    $('selCount').textContent = ids.length ? T('selected', { n: ids.length }) : '';
    var all = shownItems.length > 0 && shownItems.every(function (it) { return state.selected[it.id]; });
    $('selAll').checked = all; $('selAll').indeterminate = !all && shownItems.some(function (it) { return state.selected[it.id]; });
  }
  function row(it) {
    var cover = it.icon ? h('img', { src: it.icon, alt: '' }) : h('div', { 'class': 'noicon' });
    var pick = h('input', { type: 'checkbox', 'class': 'pick', 'aria-label': T('row.select', { title: it.title }) });
    pick.checked = !!state.selected[it.id];
    pick.onchange = function () { if (pick.checked) state.selected[it.id] = true; else delete state.selected[it.id]; renderSelection(); };
    var everyone = it.audience === 'everyone';
    var meta = (it.comment ? it.comment + ' · ' : '') + it.url;
    return h('li', { 'class': 'item' + (it.hidden ? ' hidden' : '') }, pick, cover,
      h('div', { 'class': 'text' }, h('div', { 'class': 'name' }, document.createTextNode(it.title), h('span', { 'class': 'badge' + (everyone ? ' everyone' : ''), text: everyone ? T('aud.everyone') : T('aud.admins.badge'), title: everyone ? T('aud.everyone.badge.tip') : T('aud.admins.badge.tip') }), it.hidden ? h('span', { 'class': 'badge', text: T('hidden.badge'), title: T('hidden.badge.tip') }) : null), h('div', { 'class': 'meta', text: meta })),
      h('div', { 'class': 'btns' },
        iconButton('edit', T('row.edit'), function () { openEditor(it); }),
        iconButton('copy', T('row.clone'), function () { openClone(it); }),
        iconButton('delete', T('row.delete'), function () { remove(it); }, 'danger')));
  }
  // a translucent cover with a spinner and a line of text while something slow runs, so nothing seems to change by itself
  function busy(text, work) {
    $('busyText').textContent = text; $('busy').hidden = false;
    var done = function () { $('busy').hidden = true; };
    return work().then(function (v) { done(); return v; }, function (e) { done(); throw e; });
  }
  // the screen of a list with nothing in it: where to start, with the names of the buttons in bold
  function bare(k) { return T(k).replace(/[….\s]+$/, ''); }
  function fillEmpty() {
    var box = $('empty'), acts = h('div', { 'class': 'emptyacts' });
    [['importDockerBtn', bare('import.docker'), 'empty.docker', true], ['importProxyBtn', bare('import.proxy'), 'empty.proxy'], ['importFileBtn', bare('import.file'), 'empty.file'], ['add', bare('add'), 'empty.add']].forEach(function (a) {
      var b = h('button', { type: 'button', 'class': 'emptyact' + (a[3] ? ' first' : '') }, h('b', { text: a[1] }), h('small', { text: T(a[2]) }));
      b.onclick = function () { $(a[0]).click(); }; acts.appendChild(b);
    });
    box.textContent = ''; box.appendChild(h('h2', { text: T('empty.title') })); box.appendChild(h('p', { 'class': 'emptylead', text: T('empty.lead') })); box.appendChild(acts);
  }
  function render() {
    var ul = $('list'); ul.textContent = '';
    var total = state.items.length, needle = $('filter').value.trim().toLowerCase();
    shownItems = state.items.filter(function (it) { return !needle || (it.title + '\n' + it.url + '\n' + it.comment).toLowerCase().indexOf(needle) !== -1; });
    var hiddenCount = state.items.filter(function (it) { return it.hidden; }).length;
    $('count').textContent = total === 0 ? '' : (needle ? TN('count.of', total, { shown: shownItems.length }) : TN('count.total', total)) + (hiddenCount ? ' · ' + T('count.hidden', { n: hiddenCount }) : '');
    shownItems.forEach(function (it) { ul.appendChild(row(it)); });
    $('empty').hidden = total > 0; if (!$('empty').firstChild) fillEmpty();
    document.querySelector('.toolbar').hidden = total === 0;   // nothing to select, filter or export yet
    $('nomatch').hidden = total === 0 || shownItems.length > 0;
    renderSelection();
  }
  function load() {
    return api('GET', 'shortcuts').then(function (list) {
      state.items = list;
      var keep = {}; list.forEach(function (it) { if (state.selected[it.id]) keep[it.id] = true; }); state.selected = keep;   // forget deleted ones
      render();
    });
  }
  $('selAll').onchange = function () {
    var on = this.checked; shownItems.forEach(function (it) { if (on) state.selected[it.id] = true; else delete state.selected[it.id]; }); render();
  };

  // ---- import from DSM's reverse proxy rules (read-only) ---------------------------------------------------------------------------------------------
  function hostOf(url) { try { var u = new URL(url); return { scheme: u.protocol.replace(':', ''), host: u.hostname.toLowerCase(), port: Number(u.port) || (u.protocol === 'https:' ? 443 : 80) }; } catch (e) { return null; } }
  function titleFromRule(r) { var t = String(r.description || '').replace(/\s+/g, ' ').trim(); t = t ? t.charAt(0).toUpperCase() + t.slice(1) : r.host; return Rules.title(t) ? r.host.slice(0, 60) : t; }
  function colorFor(text) { var n = 0; for (var i = 0; i < text.length; i++) n = (n * 31 + text.charCodeAt(i)) >>> 0; return 'hsl(' + (n % 360) + ',55%,42%)'; }
  function masterFromDataUrl(src) {
    return new Promise(function (ok, no) { var img = new Image(); img.onload = function () { try { ok({ master: masterFromImage(img), size: Math.max(img.naturalWidth || 0, img.naturalHeight || 0) }); } catch (e) { no(e); } }; img.onerror = function () { no(new Error('unreadable image')); }; img.src = src; });
  }
  // Add stays disabled until something is ticked; the Select all box mirrors the list
  function proxySync() {
    var boxes = [].slice.call($('proxyList').querySelectorAll('input')), on = boxes.filter(function (b) { return b.checked; }).length;
    $('proxyGo').disabled = on === 0; $('proxyAll').checked = boxes.length > 0 && on === boxes.length; $('proxyAll').indeterminate = on > 0 && on < boxes.length;
  }
  $('proxyAll').onchange = function () { var on = this.checked; [].forEach.call($('proxyList').querySelectorAll('input'), function (b) { b.checked = on; }); proxySync(); };
  function openProxyImport() {
    $('proxyError').hidden = true; $('proxyProgress').textContent = '';
    api('GET', 'proxy').then(function (r) {
      var known = {}; state.items.forEach(function (it) { var a = hostOf(it.url); if (a) known[a.scheme + '|' + a.host + '|' + a.port] = true; });
      var fresh = r.rules.filter(function (x) { return !known[x.scheme + '|' + x.host + '|' + x.port]; });
      var box = $('proxyList'); box.textContent = '';
      if (!fresh.length) { box.appendChild(h('span', { 'class': 'none', text: r.rules.length ? T('proxy.allhave') : T('proxy.norules') })); }
      fresh.forEach(function (x, i) {
        var cb = h('input', { type: 'checkbox', 'data-i': String(i) }); cb.checked = true; cb.onchange = proxySync;
        box.appendChild(h('label', { 'class': 'check' }, cb, h('span', {}, document.createTextNode(titleFromRule(x)), h('small', { text: x.url }))));
      });
      state.freshRules = fresh;
      $('proxyAllRow').hidden = fresh.length < 2; proxySync();
      $('proxyDlg').showModal();
    }).catch(function (e) { say(T('proxy.fail', { why: e.message }), true); });
  }
  $('proxyCancel').onclick = function () { $('proxyDlg').close(); };
  $('proxyForm').onsubmit = function (ev) {
    ev.preventDefault();
    var picked = [].slice.call($('proxyList').querySelectorAll('input:checked')).map(function (c) { return state.freshRules[Number(c.getAttribute('data-i'))]; });
    if (!picked.length) return;
    var fetchIt = $('proxyFetch').checked, out = [];
    $('proxyGo').disabled = true; $('proxyError').hidden = true;
    picked.reduce(function (chain, rule, i) {
      return chain.then(function () {
        $('proxyProgress').textContent = T(fetchIt ? 'proxy.reading' : 'proxy.preparing', { i: i + 1, n: picked.length });
        var sc = { title: titleFromRule(rule), comment: '', url: rule.url, audience: 'admins' };
        var tile = function () { sc.icons = sizedFrom(masterFromTile(Array.from(sc.title)[0] || '?', colorFor(rule.host))); };
        if (!fetchIt) { tile(); out.push(sc); return; }
        return api('POST', 'fetch', { url: rule.url }).then(function (f) {
          if (f.title && !Rules.title(f.title)) sc.title = f.title;
          if (f.comment && !Rules.comment(f.comment)) sc.comment = f.comment;
          return f.icon ? masterFromDataUrl(f.icon.dataUrl).then(function (m) { sc.icons = sizedFrom(m.master); }, tile) : tile();
        }).catch(tile).then(function () { out.push(sc); });
      });
    }, Promise.resolve()).then(function () {
      return api('POST', 'import', { format: 'custom-shortcuts', schemaVersion: 2, mode: 'add', shortcuts: out });
    }).then(function (r) {
      $('proxyDlg').close(); return afterChange(TN('proxy.added', r.new.length));
    }).catch(function (e) { $('proxyError').hidden = false; $('proxyError').textContent = e.message; $('proxyGo').disabled = false; });
  };

  // ---- import from Docker containers (read-only): one row per container ------------------------------------------------------------------
  // The address is the reverse proxy rule that leads to one of its ports; without one, this NAS and the port that answered with a web
  // page. A container with several ports is still one row: the address list holds the choices, the Ports column shows them all.
  function nasHost() { var n = location.hostname; return n.indexOf(':') >= 0 ? '[' + n + ']' : n; }
  function friendlyName(name) { var t = String(name).replace(/[_-](server|web|app|main)$/i, '').replace(/[_.-]+/g, ' ').trim(); return t.replace(/\b[a-z]/g, function (c) { return c.toUpperCase(); }) || name; }
  var dockerRows = [], dockerRun = 0, dockerCache = {};
  function dockerBuildRows(list) {
    return list.map(function (c) {
      var options = [], seen = {};
      function add(url, label, p, kind) { var k = Rules.urlKey(url); if (seen[k]) return; seen[k] = true; options.push({ url: url, label: label, port: p.port, scheme: p.scheme || 'http', kind: kind }); }
      var direct = function (p) { return (p.scheme || 'http') + '://' + nasHost() + ':' + p.port + '/'; };
      c.ports.forEach(function (p) { p.proxy.forEach(function (r) { add(r.url, r.url, p, 'proxy'); }); });
      c.ports.filter(function (p) { return !p.proxy.length && p.web !== false; }).forEach(function (p) { add(direct(p), direct(p), p, 'web'); });
      c.ports.filter(function (p) { return !p.proxy.length && p.web === false; }).forEach(function (p) { add(direct(p), direct(p), p, 'noweb'); });
      var row = { c: c, options: options, pick: 0, web: options.some(function (o) { return o.kind !== 'noweb'; }) };
      row.added = dockerAdded(row);
      return row;
    });
  }
  // already has a shortcut: one remembers this container, or one opens one of its addresses (the title is never compared)
  function dockerAdded(r) {
    var keys = r.options.map(function (o) { return Rules.urlKey(o.url); });
    return state.items.some(function (it) { return it.container === r.c.name || keys.indexOf(Rules.urlKey(it.url)) >= 0; });
  }
  function dockerKey(r) { var o = r.options[r.pick || 0]; return r.c.name + ':' + (o ? o.port : ''); }
  function dockerTitle(r) {
    var f = dockerCache[dockerKey(r)], name = friendlyName(r.c.name);
    return f && f.title && !Rules.title(f.title) ? f.title : (Rules.title(name) ? r.c.name.slice(0, 60) : name);
  }
  function dockerShown() {
    var all = $('dockerShowAll').checked, added = $('dockerShowAdded').checked;
    return dockerRows.filter(function (r) { return (all || r.web) && (added || !r.added); });
  }
  function dockerSync() {
    var boxes = [].slice.call($('dockerList').querySelectorAll('.dockerrow input[type=checkbox]:not(:disabled)')), on = boxes.filter(function (b) { return b.checked; }).length;
    $('dockerGo').disabled = on === 0; $('dockerGoText').textContent = T(on ? 'docker.go.n' : 'proxy.go', { n: on }); var all = $('dockerAll'); if (all) { all.checked = boxes.length > 0 && on === boxes.length; all.indeterminate = on > 0 && on < boxes.length; all.style.visibility = boxes.length < 2 ? 'hidden' : ''; }
  }
  // the parts of a row that change when the page has been read
  function dockerPaint(r) {
    if (!r.dom) return;
    var f = dockerCache[dockerKey(r)];
    r.dom.title.textContent = dockerTitle(r);
    if (f && f.thumb) { r.dom.icon.src = f.thumb; r.dom.icon.hidden = false; } else { r.dom.icon.removeAttribute('src'); r.dom.icon.hidden = true; }
  }
  // the ports column: the port the shortcut will use first, then the other ports that answer with a web page, then the rest, each
  // group by port number; so the order does not depend on how Docker happened to list them. It follows the address list.
  function dockerPorts(r) {
    var chosen = r.options[r.pick || 0], box = r.dom.ports;
    var rank = function (p) { return chosen && chosen.port === p.port ? 0 : (p.web === false ? 2 : 1); };
    box.textContent = '';
    r.c.ports.slice().sort(function (a, b) { return (rank(a) - rank(b)) || (a.port - b.port); }).forEach(function (p) {
      var pill = h('span', { 'class': 'port' + (rank(p) === 0 ? ' live' : '') + (p.web === false ? ' noweb' : ''), text: p.port + ' → ' + p.container });
      if (p.web === false) pill.title = T('docker.port.noweb', { port: p.port });
      box.appendChild(pill);
    });
  }
  function dockerRender() {
    var box = $('dockerList'), keep = {};
    [].forEach.call(box.querySelectorAll('input[type=checkbox]:checked'), function (b) { keep[b.getAttribute('data-k')] = true; });
    box.textContent = '';
    var hiddenAdded = dockerRows.filter(function (r) { return r.added && (r.web || $('dockerShowAll').checked); }).length;
    $('dockerShowAddedText').textContent = T('docker.showadded', { n: hiddenAdded });
    var rows = dockerShown();
    if (!rows.length) { box.appendChild(h('span', { 'class': 'none', text: T('docker.none') })); dockerSync(); return; }
    var headBox = h('input', { type: 'checkbox', id: 'dockerAll', 'aria-label': T('selectall') });
    headBox.onchange = function () { var on = headBox.checked; [].forEach.call($('dockerList').querySelectorAll('.dockerrow input[type=checkbox]:not(:disabled)'), function (b) { b.checked = on; }); dockerSync(); };
    box.appendChild(h('div', { 'class': 'dockerhead' }, headBox, h('span'), h('span', { text: T('docker.col.container') }), h('span', { text: T('docker.col.address') }), h('span', { text: T('docker.col.ports') })));
    rows.forEach(function (r) {
      var key = r.c.name;
      var cb = h('input', { type: 'checkbox', 'data-k': key });
      cb.checked = !!keep[key]; cb.disabled = !r.options.length || r.added; cb.onchange = dockerSync;
      var icon = h('img', { alt: '', hidden: 'hidden' }), iconBox = h('span', { 'class': 'dockericon' }, icon), title = h('b', { text: dockerTitle(r) });
      var meta = [r.c.name, T(r.c.running ? 'docker.running' : 'docker.stopped')];
      if (r.c.image) meta.push(r.c.image);
      if (!r.options.length) meta.push(T(r.c.hostNetwork ? 'docker.hostnet' : 'docker.noport'));
      var nameCell = h('span', { 'class': 'dockername' }, h('span', {}, title, r.added ? h('span', { 'class': 'badge', text: T('docker.badge.added') }) : null), h('small', { text: meta.join(' · ') }));
      var addr;
      if (r.options.length > 1 && !r.added) {
        addr = h('select', { 'aria-label': T('docker.address', { name: dockerTitle(r) }) });
        r.options.forEach(function (o, i) { addr.appendChild(h('option', { value: String(i), text: o.label })); });
        addr.value = String(r.pick || 0);
        addr.onchange = function () { r.pick = Number(addr.value); dockerPorts(r); dockerPaint(r); dockerLoad(); };
      } else { addr = h('span', { 'class': 'dockeraddr', text: r.options.length ? r.options[r.pick || 0].url : '' }); }
      var ports = h('span', { 'class': 'dockerports' });
      box.appendChild(h('label', { 'class': 'dockerrow' + (r.added ? ' added' : '') + (!r.web && !r.added ? ' quiet' : '') }, cb, iconBox, nameCell, addr, ports));
      r.dom = { icon: icon, title: title, cb: cb, ports: ports };
      dockerPorts(r);
      dockerPaint(r);
    });
    dockerSync();
  }
  // Reads a row's page on the NAS (title, comment, icon), so the table shows what the shortcut would get. All the web rows are read as
  // soon as the list is up, several at a time and with short time limits; the result is kept for Add.
  function dockerFetch(r) {
    var o = r.options[r.pick || 0], key = dockerKey(r);
    return api('POST', 'fetch', { url: o.url, via: o.scheme + '://127.0.0.1:' + o.port + '/', iconUrl: r.c.icon || undefined, quick: true }).then(function (f) {
      var e = { title: f.title || '', comment: f.comment || '', master: null, size: 0, thumb: '' };
      if (!f.icon) return e;
      return masterFromDataUrl(f.icon.dataUrl).then(function (m) { e.master = m.master; e.size = m.size; e.thumb = sizedFrom(m.master)['48']; return e; }, function () { return e; });
    }, function () { return { title: '', comment: '', master: null, size: 0, thumb: '' }; }).then(function (e) { dockerCache[key] = e; });
  }
  function dockerLoad() {
    var run = dockerRun;
    function one() {
      if (run !== dockerRun) return Promise.resolve();
      var r = dockerShown().filter(function (x) { return x.web && !x.added && !dockerCache[dockerKey(x)] && !x.pending; })[0];
      if (!r) return Promise.resolve();
      r.pending = dockerFetch(r).then(function () { r.pending = null; if (run === dockerRun) dockerPaint(r); });
      return r.pending.then(one);
    }
    for (var i = 0; i < 8; i++) one();
  }
  function openDockerImport() {
    dockerRun++; dockerCache = {}; dockerRows = [];
    $('dockerError').hidden = true; $('dockerProgress').textContent = ''; $('dockerNote').hidden = true;
    $('dockerList').textContent = ''; $('dockerGo').disabled = true;
    $('dockerShowAdded').checked = false; $('dockerShowAll').checked = false;
    $('dockerList').appendChild(h('span', { 'class': 'none', text: T('docker.loading') }));
    $('dockerDlg').showModal();
    api('GET', 'docker').then(function (r) {
      if (!r.available) { $('dockerList').textContent = ''; $('dockerList').appendChild(h('span', { 'class': 'none', text: T('docker.missing') })); return; }
      if (!r.proxyOk) { $('dockerNote').textContent = T('docker.noproxy'); $('dockerNote').hidden = false; }
      dockerRows = dockerBuildRows(r.containers); dockerRender(); dockerLoad();
    }).catch(function (e) { $('dockerList').textContent = ''; $('dockerError').hidden = false; $('dockerError').textContent = T('docker.fail', { why: e.message }); });
  }
  $('dockerCancel').onclick = function () { $('dockerDlg').close(); };
  $('dockerDlg').addEventListener('close', function () { dockerRun++; });
  $('dockerShowAdded').onchange = function () { dockerRender(); dockerLoad(); };
  $('dockerShowAll').onchange = function () { dockerRender(); dockerLoad(); };
  $('dockerForm').onsubmit = function (ev) {
    ev.preventDefault();
    var picked = [].slice.call($('dockerList').querySelectorAll('input[type=checkbox]:checked')).map(function (c) { return c.getAttribute('data-k'); })
      .map(function (k) { return dockerRows.filter(function (r) { return r.c.name === k; })[0]; }).filter(Boolean);
    if (!picked.length) return;
    var out = [];
    $('dockerGo').disabled = true; $('dockerError').hidden = true;
    picked.reduce(function (chain, r, i) {
      return chain.then(function () {
        $('dockerProgress').textContent = T('proxy.reading', { i: i + 1, n: picked.length });
        var o = r.options[r.pick || 0];
        return (dockerCache[dockerKey(r)] ? Promise.resolve() : (r.pending || dockerFetch(r))).then(function () {
          var f = dockerCache[dockerKey(r)], name = friendlyName(r.c.name);
          var sc = { title: Rules.title(name) ? r.c.name.slice(0, 60) : name, comment: '', url: o.url, audience: 'admins', container: r.c.name };
          if (f && f.title && !Rules.title(f.title)) sc.title = f.title;
          if (f && f.comment && !Rules.comment(f.comment)) sc.comment = f.comment;
          sc.icons = sizedFrom(f && f.master ? f.master : masterFromTile(Array.from(sc.title)[0] || '?', colorFor(r.c.name)));
          out.push(sc);
        });
      });
    }, Promise.resolve()).then(function () {
      return api('POST', 'import', { format: 'custom-shortcuts', schemaVersion: 3, mode: 'add', shortcuts: out });
    }).then(function (r) {
      $('dockerDlg').close(); return afterChange(TN('docker.added', r.new.length));
    }).catch(function (e) { $('dockerError').hidden = false; $('dockerError').textContent = e.message; $('dockerGo').disabled = false; });
  };

  // ---- fetch title, comment and icon from the address (one button press, suggestions only) -------------------
  // fetched text is cut to the field's limit (on a word where possible) so "Use selected" can never overflow it
  function clip(text, max) { var t = String(text).trim(); if (t.length <= max) return t; t = t.slice(0, max - 1); var sp = t.lastIndexOf(' '); if (sp > max * 0.6) t = t.slice(0, sp); return t.trimEnd() + '…'; }
  var suggestion = null;
  function fetchMessage(t, isErr) { $('fetchMsg').hidden = !t; $('fetchMsg').textContent = t || ''; $('fetchMsg').className = 'hint small' + (isErr ? ' error' : ''); }
  $('fetchBtn').onclick = function () {
    var u = $('fUrl').value.trim();
    if (Rules.url(u)) { fetchMessage(T('fetch.valid'), true); return; }
    $('fetchBtn').disabled = true; $('fetchBox').hidden = true; fetchMessage(T('fetch.reading', { url: u }));
    api('POST', 'fetch', { url: u }).then(function (f) {
      var iconP = f.icon ? masterFromDataUrl(f.icon.dataUrl).catch(function () { return null; }) : Promise.resolve(null);
      return iconP.then(function (m) {
        suggestion = { title: f.title, comment: f.comment, icon: m };
        if (!f.title && !f.comment && !m) { fetchMessage((f.notes && f.notes.map(local).join(' ')) || T('fetch.nothing')); return; }
        fetchMessage((f.notes || []).map(local).join(' '));
        $('sugTitle').textContent = f.title || ''; $('sugComment').textContent = f.comment || '';
        // only what was found is offered; nothing found for a part means no row for it
        $('rowTitle').hidden = !f.title; $('rowComment').hidden = !f.comment; $('rowIcon').hidden = !m;
        $('useTitle').checked = !!f.title && !$('fTitle').value.trim();
        $('useComment').checked = !!f.comment && !$('fComment').value.trim();
        $('useIcon').checked = !!m && !state.iconTouched && !(state.editing && state.editing.icon);
        $('sugIconNote').textContent = m ? '(' + (f.icon.source || T('sug.found')) + (m.size ? ', ' + T('sug.px', { n: m.size }) : '') + (m.size && m.size < 256 ? '; ' + T('sug.small') : '') + ')' : '';
        var c = $('fetchIcon').getContext('2d'); c.clearRect(0, 0, 48, 48); if (m) c.drawImage(m.master, 0, 0, 48, 48);
        $('fetchBox').hidden = false;
      });
    }).catch(function (e) { fetchMessage(e.message, true); }).then(function () { $('fetchBtn').disabled = false; });
  };
  $('fetchDismiss').onclick = function () { $('fetchBox').hidden = true; suggestion = null; };
  $('fetchApply').onclick = function () {
    if (!suggestion) return;
    if ($('useTitle').checked && suggestion.title) { $('fTitle').value = clip(suggestion.title, Rules.LIMITS.title); $('fTitle').dataset.touched = '1'; syncLetter(); }
    if ($('useComment').checked && suggestion.comment) { $('fComment').value = clip(suggestion.comment, Rules.LIMITS.comment); }
    if ($('useIcon').checked && suggestion.icon) { setIcons(suggestion.icon.master, suggestion.icon.size); }
    $('fetchBox').hidden = true; suggestion = null; fetchMessage(''); validateForm(false);
  };

  // ---- show / hide ----------------------------------------------------------------------------------------------------
  function setHidden(ids, hidden) {
    var call = ids.length === 1 ? api('PATCH', 'shortcuts/' + ids[0], { hidden: hidden }) : api('POST', 'visibility', { hidden: hidden, ids: ids });
    return call.then(function () { return afterChange(); }).catch(function (e) { say(e.message, true); });
  }
  $('selHide').onclick = function () { setHidden(selectedIds(), true); };
  $('selDelete').onclick = function () {
    var ids = selectedIds(); if (!ids.length) return;
    if (!window.confirm(TN('sel.delete.ask', ids.length))) return;
    busy(TN('busy.delete', ids.length), function () {
      return api('POST', 'shortcuts/delete', { ids: ids }).then(function (r) { return afterChange(TN('set.del.done', r.deleted)); });
    }).catch(function (e) { say(e.message, true); return afterChange(); });
  };
  $('selShow').onclick = function () { setHidden(selectedIds(), false); };

  // ---- settings -------------------------------------------------------------------------------------------------------
  var SETTING_BOXES = { enabled: 'sEnabled', mark: 'sMark' };
  // while the global switch is off the status bar says so, in red, until it is turned back on
  function renderOff() { $('offNote').hidden = state.settings.enabled !== false; }
  function loadSettings() {
    return api('GET', 'settings').then(function (s) { state.settings = s; renderOff(); Object.keys(SETTING_BOXES).forEach(function (k) { $(SETTING_BOXES[k]).checked = !!s[k]; }); });
  }
  $('settings').onclick = function () { $('settingsDlg').showModal(); };
  Object.keys(SETTING_BOXES).forEach(function (k) {
    $(SETTING_BOXES[k]).onchange = function () {
      var body = {}; body[k] = this.checked;
      api('PUT', 'settings', body).then(function (s) { state.settings = s; renderOff(); return afterChange(); }).catch(function (e) { say(e.message, true); return loadSettings(); });
    };
  });

  // ---- icons: everything is drawn in the browser, the server only stores PNGs ----------------------------------
  function canvasFor(size) { var c = document.createElement('canvas'); c.width = c.height = size; return c; }
  function sizedFrom(master) {
    var out = {};
    SIZES.forEach(function (s) {
      var c = canvasFor(s), x = c.getContext('2d');
      x.imageSmoothingEnabled = true; x.imageSmoothingQuality = 'high';
      x.drawImage(master, 0, 0, s, s);
      out[String(s)] = c.toDataURL('image/png');
    });
    return out;
  }
  function masterFromImage(img) {
    var c = canvasFor(256), x = c.getContext('2d');
    var iw = img.naturalWidth || img.width || 256, ih = img.naturalHeight || img.height || 256;
    var r = Math.min(256 / iw, 256 / ih) || 1;
    var w = iw * r, hgt = ih * r;
    x.imageSmoothingQuality = 'high';
    x.drawImage(img, (256 - w) / 2, (256 - hgt) / 2, w, hgt);
    return c;
  }
  function masterFromTile(letter, color) {
    var c = canvasFor(256), x = c.getContext('2d');
    x.fillStyle = color; x.beginPath();
    if (x.roundRect) x.roundRect(0, 0, 256, 256, 56); else x.rect(0, 0, 256, 256);
    x.fill();
    x.fillStyle = '#fff'; x.font = '600 150px system-ui, sans-serif'; x.textAlign = 'center'; x.textBaseline = 'middle';
    x.fillText((letter || '?').toUpperCase(), 128, 138);
    return c;
  }
  function setIcons(master, sourceSize) {
    state.icons = sizedFrom(master); state.iconTouched = true;
    var p = $('preview').getContext('2d'); p.clearRect(0, 0, 64, 64); p.drawImage(master, 0, 0, 64, 64);
    // a source smaller than the biggest menu icon is stretched: say so instead of silently making it soft
    $('iconNote').textContent = sourceSize && sourceSize < 256
      ? T('icon.note.soft', { n: sourceSize })
      : T('icon.note.default');
  }
  // the tile shows the chosen character, or the first letter of the title when none is chosen
  // the letter box shows what the tile will use: it follows the title's first letter until the person types their own
  function syncLetter() {
    var box = $('fLetter'); if (box.dataset.manual === '1') return;
    var t = $('fTitle').value.trim(); box.value = t ? Array.from(t)[0] : '';
    checkField(FIELDS[3], false);
  }
  function tileLetter() { var l = $('fLetter').value.trim(); if (l && !Rules.letter(l)) return l; var t = $('fTitle').value.trim(); return t ? Array.from(t)[0] : '?'; }
  function useImageSource(src, onFail) {
    var img = new Image();
    img.onload = function () { try { setIcons(masterFromImage(img), Math.max(img.naturalWidth || 0, img.naturalHeight || 0)); } catch (e) { onFail(T('icon.err.use')); } };
    img.onerror = function () { onFail(T('icon.err.read')); };
    img.src = src;
  }
  function useImageBlob(file) {
    if (!/^image\//.test(file.type)) { formError(T('icon.err.type')); return; }
    if (file.size > 8 * 1024 * 1024) { formError(T('icon.err.big')); return; }
    var fr = new FileReader();
    fr.onload = function () { formError(''); useImageSource(fr.result, formError); };
    fr.readAsDataURL(file);
  }
  $('pick').onclick = function () { $('iconFile').click(); };
  $('iconFile').onchange = function () { var f = this.files[0]; this.value = ''; if (f) useImageBlob(f); };
  $('tile').onclick = function () { if (!checkField(FIELDS[3], true)) return; setIcons(masterFromTile(tileLetter(), $('fColor').value)); };
  // paste an image from the clipboard (focus the paste box and press Ctrl+V), or drop an image file on it
  function fromClipboard(ev, strict) {
    var items = (ev.clipboardData && ev.clipboardData.items) || [], file = null;
    for (var i = 0; i < items.length; i++) if (items[i].kind === 'file' && /^image\//.test(items[i].type)) { file = items[i].getAsFile(); break; }
    if (file) { ev.preventDefault(); useImageBlob(file); }
    else if (strict) { ev.preventDefault(); formError(T('icon.err.clip')); }
  }
  $('pasteZone').addEventListener('paste', function (ev) { fromClipboard(ev, true); });
  $('editor').addEventListener('paste', function (ev) { if (ev.target && /^(INPUT|TEXTAREA)$/.test(ev.target.tagName)) return; fromClipboard(ev, false); });
  ['dragenter', 'dragover'].forEach(function (n) { $('pasteZone').addEventListener(n, function (ev) { ev.preventDefault(); $('pasteZone').classList.add('over'); }); });
  ['dragleave', 'drop'].forEach(function (n) { $('pasteZone').addEventListener(n, function () { $('pasteZone').classList.remove('over'); }); });
  $('pasteZone').addEventListener('drop', function (ev) { ev.preventDefault(); var f = ev.dataTransfer && ev.dataTransfer.files && ev.dataTransfer.files[0]; if (f) useImageBlob(f); });
  $('pasteZone').addEventListener('click', function () { $('pasteZone').focus(); });

  // ---- editor ---------------------------------------------------------------------------------------------------
  function formError(msg) { var e = $('formError'); e.hidden = !msg; e.textContent = msg || ''; }
  // Live validation: a field is checked as you type once it has content, and always when you leave it. Save stays
  // disabled until every field passes. The rules live in validate.js, shared with the server.
  var FIELDS = [['fTitle', 'eTitle', Rules.title], ['fUrl', 'eUrl', Rules.url], ['fComment', 'eComment', Rules.comment], ['fLetter', 'eLetter', Rules.letter]];
  function checkField(f, show) {
    var input = $(f[0]), msg = f[2](input.value), box = $(f[1]);
    var showIt = show && !!msg;
    input.setAttribute('aria-invalid', showIt ? 'true' : 'false');
    box.hidden = !showIt; box.textContent = showIt ? msg : '';
    return !msg;
  }
  // a gentle heads-up, not an error: another shortcut already opens this address
  function checkDuplicate() {
    var v = $('fUrl').value, w = $('wUrl'); w.hidden = true;
    if (Rules.url(v)) return;
    var key = Rules.urlKey(v), other = state.items.filter(function (it) { return (!state.editing || it.id !== state.editing.id) && Rules.urlKey(it.url) === key; })[0];
    if (other) { w.textContent = T('ed.dup', { title: other.title }); w.hidden = false; }
  }
  function validateForm(showAll) {
    var ok = true;
    FIELDS.forEach(function (f) { var touched = showAll || $(f[0]).dataset.touched === '1' || $(f[0]).value !== ''; if (!checkField(f, touched)) ok = false; });
    $('save').disabled = !ok; checkDuplicate();
    return ok;
  }
  $('fTitle').addEventListener('input', syncLetter);
  $('fLetter').addEventListener('input', function () { if (this.value.trim()) this.dataset.manual = '1'; else { delete this.dataset.manual; syncLetter(); } });
  FIELDS.forEach(function (f) {
    $(f[0]).addEventListener('input', function () { formError(''); validateForm(false); });
    $(f[0]).addEventListener('blur', function () { $(f[0]).dataset.touched = '1'; validateForm(false); });
  });
  function paintPreview(src) {
    var p = $('preview').getContext('2d'); p.clearRect(0, 0, 64, 64);
    if (src) { var img = new Image(); img.onload = function () { p.drawImage(img, 0, 0, 64, 64); }; img.src = src; }
  }
  function openEditor(it, from) {
    state.editing = it || null; state.icons = null; state.iconTouched = false; formError(''); $('fetchBox').hidden = true; fetchMessage(''); suggestion = null;
    FIELDS.forEach(function (f) { delete $(f[0]).dataset.touched; }); delete $('fLetter').dataset.manual;
    var src = it || from;
    $('editorTitle').textContent = it ? T('ed.edit') : from ? T('ed.clone') : T('ed.add');
    $('fTitle').value = it ? it.title : from ? T('ed.copy', { title: from.title }) : ''; $('fComment').value = src ? src.comment : ''; $('fUrl').value = src ? src.url : '';
    $('fAudience').value = src ? src.audience : 'admins';
    syncLetter(); paintPreview(src && src.icon);
    $('iconNote').textContent = it ? T('icon.note.edit') : from ? T('icon.note.clone') : T('icon.note.new');
    $('editor').showModal(); validateForm(false);
    if (from) { $('fUrl').focus(); $('fUrl').select(); } else { $('fTitle').focus(); }
  }
  // a clone carries the full-size icons too, so fetch them with an export of just that shortcut
  function openClone(it) {
    api('GET', 'export?ids=' + it.id).then(function (f) {
      var sc = f.shortcuts[0]; openEditor(null, it);
      if (sc && sc.icons) { state.icons = sc.icons; state.iconTouched = true; }
    }).catch(function (e) { say(e.message, true); });
  }
  $('add').onclick = function () { openEditor(null); };
  $('cancel').onclick = function () { $('editor').close(); };
  $('form').onsubmit = function (ev) {
    ev.preventDefault(); formError('');
    if (!validateForm(true)) return;
    var body = { title: $('fTitle').value.trim(), comment: $('fComment').value.trim(), url: $('fUrl').value.trim(), audience: $('fAudience').value };
    if (!state.editing && !state.iconTouched) setIcons(masterFromTile(tileLetter(), $('fColor').value));
    if (state.iconTouched) body.icons = state.icons;
    $('save').disabled = true;
    var req = state.editing ? api('PUT', 'shortcuts/' + state.editing.id, body) : api('POST', 'shortcuts', body);
    req.then(function () { $('editor').close(); return afterChange(); })
      .catch(function (e) {
        // a 502 means the shortcut was stored but DSM would not update who can see it: show it, the list is current
        if (e.status === 502) { $('editor').close(); say(T('ed.saved502', { why: e.message }), true); return load(); }
        formError(e.message);
      })
      .then(function () { $('save').disabled = false; });
  };
  function remove(it) {
    if (!window.confirm(T('row.delete.ask', { title: it.title }))) return;
    api('DELETE', 'shortcuts/' + it.id).then(function () { return afterChange(); }).catch(function (e) { say(e.message, true); });
  }

  $('filter').oninput = render;

  // ---- export ---------------------------------------------------------------------------------------------------------
  function download(data, name) {
    var a = h('a', { href: URL.createObjectURL(new Blob([JSON.stringify(data, null, 2)], { type: 'application/json' })), download: name });
    document.body.appendChild(a); a.click(); a.remove(); setTimeout(function () { URL.revokeObjectURL(a.href); }, 1000);
  }
  // withoutHost: the file keeps the path and port; whoever imports it types their own host name once
  function templated(file) {
    file.shortcuts.forEach(function (sc) {
      try { var u = new URL(sc.url); sc.urlTemplate = u.protocol + '//{host}' + (u.port ? ':' + u.port : '') + u.pathname + u.search; delete sc.url; } catch (e) { /* keep the address */ }
    });
    return file;
  }
  function slug(s) { return String(s).toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '').slice(0, 40) || 'shortcut'; }
  function exportIds(ids, withoutHost) {
    api('GET', ids ? 'export?ids=' + ids.join(',') : 'export').then(function (data) {
      if (withoutHost) data = templated(data);
      var name = ids && ids.length === 1 ? 'shortcut-' + slug(data.shortcuts[0] ? data.shortcuts[0].title : '') + '.json' : ids ? 'custom-shortcuts-selection.json' : 'custom-shortcuts.json';
      download(data, name);
    }).catch(function (e) { say(e.message, true); });
  }
  $('selExport').onclick = function (ev) { ev.stopPropagation(); var open = $('exportMenu').hidden; closeMenus(); toggleMenu('exportMenu', 'selExport', open); };
  $('exportAsIs').onclick = function () { closeMenus(); exportIds(selectedIds(), false); };
  $('exportNoHost').onclick = function () { closeMenus(); exportIds(selectedIds(), true); };

  // ---- import: choose a file, choose what to do with shortcuts that exist, see the result, then apply -------------
  function importFileReady(file) {
    var needsHost = file.shortcuts.some(function (sc) { return !sc.url && typeof sc.urlTemplate === 'string'; });
    state.importFile = file;
    $('importInfo').textContent = TN('imp.has', file.shortcuts.length);
    $('hostRow').hidden = !needsHost; $('eHost').hidden = true; $('importHost').value = needsHost && state.lastHost ? state.lastHost : '';
    document.querySelector('input[name=mode][value=add]').checked = true;
    $('importError').hidden = true; $('importGo').disabled = true; $('preview2').textContent = '';
    $('importDlg').showModal(); previewImport();
  }
  function importMode() { return document.querySelector('input[name=mode]:checked').value; }
  // fill the host into templated addresses; returns null (and says why) when the host is missing or wrong
  function resolved() {
    var f = state.importFile, host = $('importHost').value.trim();
    var needsHost = !$('hostRow').hidden;
    var out = f.shortcuts.map(function (sc) {
      var copy = Object.assign({}, sc);
      if (!copy.url && typeof copy.urlTemplate === 'string') { copy.url = copy.urlTemplate.replace(/\{host\}/g, host); }
      delete copy.urlTemplate;
      return copy;
    });
    if (needsHost) {
      var bad = !host || /[\s\/:@?#]/.test(host) ? T('imp.host.bad') : '';
      $('eHost').hidden = !bad || !host; $('eHost').textContent = bad;
      if (bad) return null;
    }
    return Object.assign({}, f, { shortcuts: out });
  }
  var previewSeq = 0;
  function previewImport() {
    var body = resolved(), box = $('preview2'), seq = ++previewSeq;
    $('importError').hidden = true;
    if (!body) { box.textContent = ''; box.appendChild(h('span', { 'class': 'none', text: T('imp.host.need') })); $('importGo').disabled = true; return; }
    api('POST', 'import', Object.assign({}, body, { mode: importMode(), dryRun: true })).then(function (r) {
      if (seq !== previewSeq) return;
      box.textContent = '';
      var parts = [];
      function list(label, titles) { if (titles.length) { parts.push(h('div', {}, document.createTextNode(label + ' (' + titles.length + ')'), h('ul', {}, ...titles.slice(0, 12).map(function (t) { return h('li', { text: t }); }), titles.length > 12 ? h('li', { text: T('imp.more', { n: titles.length - 12 }) }) : null))); } }
      list(T('imp.new'), r.new); list(T('imp.updated'), r.updated); list(T('imp.same'), r.unchanged);
      list(T('imp.skipped'), r.skipped.map(function (s) { return s.title + ': ' + local(s.why); }));
      if (r.mode === 'replace') parts.unshift(h('div', { 'class': 'error', text: TN('imp.removed', r.removed) }));
      if (!parts.length) parts.push(h('span', { 'class': 'none', text: T('imp.empty') }));
      parts.forEach(function (p) { box.appendChild(p); });
      $('importGo').disabled = r.new.length + r.updated.length + (r.mode === 'replace' ? r.removed : 0) === 0;
      state.lastPreview = r;
    }).catch(function (e) { if (seq !== previewSeq) return; box.textContent = ''; $('importError').hidden = false; $('importError').textContent = e.message; $('importGo').disabled = true; });
  }
  // Import opens a small menu: from a file, or from DSM's reverse proxy rules
  var MENUS = [['importMenu', 'import'], ['exportMenu', 'selExport']];
  function toggleMenu(menuId, buttonId, open) { $(menuId).hidden = !open; $(buttonId).setAttribute('aria-expanded', open ? 'true' : 'false'); }
  function closeMenus() { MENUS.forEach(function (m) { toggleMenu(m[0], m[1], false); }); }
  $('import').onclick = function (ev) { ev.stopPropagation(); var open = $('importMenu').hidden; closeMenus(); toggleMenu('importMenu', 'import', open); };
  document.addEventListener('click', closeMenus);
  document.addEventListener('keydown', function (ev) { if (ev.key === 'Escape') closeMenus(); });
  $('importFileBtn').onclick = function () { closeMenus(); $('importFile').click(); };
  $('importProxyBtn').onclick = function () { closeMenus(); openProxyImport(); };
  $('importDockerBtn').onclick = function () { closeMenus(); openDockerImport(); };
  $('importFile').onchange = function () {
    var f = this.files[0]; this.value = '';
    if (!f) return;
    f.text().then(function (t) { return JSON.parse(t); }).then(function (file) {
      if (!file || file.format !== 'custom-shortcuts' || !Array.isArray(file.shortcuts)) { say(T('imp.notfile'), true); return; }
      importFileReady(file);
    }).catch(function () { say(T('imp.badjson'), true); });
  };
  document.querySelectorAll('input[name=mode]').forEach(function (r) { r.onchange = previewImport; });
  $('importHost').addEventListener('input', previewImport);
  $('importCancel').onclick = function () { $('importDlg').close(); };
  $('importForm').onsubmit = function (ev) {
    ev.preventDefault();
    var body = resolved(); if (!body) return;
    var mode = importMode();
    if (mode === 'replace' && !window.confirm(T('imp.replace.ask', { n: state.items.length }))) return;
    state.lastHost = $('importHost').value.trim();
    $('importGo').disabled = true;
    api('POST', 'import', Object.assign({}, body, { mode: mode })).then(function (r) {
      $('importDlg').close();
      var bits = [];
      if (r.new.length) bits.push(T('imp.n.added', { n: r.new.length })); if (r.updated.length) bits.push(T('imp.n.updated', { n: r.updated.length })); if (r.skipped.length) bits.push(T('imp.n.skipped', { n: r.skipped.length }));
      return afterChange(T('imp.done', { what: bits.join(', ') || T('imp.nothing') }));
    }).catch(function (e) { $('importError').hidden = false; $('importError').textContent = e.message; $('importGo').disabled = false; });
  };

  // ---- start ----------------------------------------------------------------------------------------------------------
  if (!token) { say(T('start.menu'), true); return; }
  api('GET', 'me').then(function (me) {
    if (!me.isAdmin) { say(T('start.admin', { user: me.user }), true); return; }
    enable(true);
    return load().then(loadSettings).then(refreshPending).then(function () {
      // re-apply who may see each shortcut: heals any rule DSM lost, costs two quick calls
      return api('POST', 'sync').then(function () {
      }).catch(function (e) { say(T('start.sync', { why: e.message }), true); });
    });
  }).catch(function (e) { say(e.status === 401 ? T('start.expired') : e.message, true); });
})();
