#!/usr/bin/env node
'use strict';
// Custom Shortcuts backend: keeps the shortcut list in SQLite and writes DSM's app config + icons from it.
// Zero dependencies (node:sqlite needs Node >= 22.13). Listens on a unix socket that DSM's nginx proxies.
// Every /api call is checked against DSM itself: the browser's session cookie + sync token must belong to an
// administrator, otherwise nothing is read or written.

const http = require('node:http');
const https = require('node:https');
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const { DatabaseSync } = require('node:sqlite');

const ICON_SIZES = [16, 24, 32, 48, 64, 72, 256];
const PREFIX = 'SYNO.SDS.CustomShortcuts.S';
const MANAGER_ICON = 'images/custom-shortcuts-{0}.png';
const MAX_BODY = 3 * 1024 * 1024;
const MAX_ICON = 400 * 1024;
const Net = require('./net.js');
const Rules = require('./web/validate.js');   // the same rules the form applies while typing
const MAX_SHORTCUTS = 500;
const MARKER = ' *';   // appended to the menu title when "mark custom shortcuts" is on
const DEFAULT_SETTINGS = { enabled: true, mark: false };
// Version of the export/import file layout. Bump it when the layout changes and keep reading every older number.
const SCHEMA_VERSION = 3;
const PNG_SIG = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
const STATIC = { '/': ['index.html', 'text/html; charset=utf-8'], '/index.html': ['index.html', 'text/html; charset=utf-8'],
                 '/app.js': ['app.js', 'text/javascript; charset=utf-8'], '/validate.js': ['validate.js', 'text/javascript; charset=utf-8'], '/style.css': ['style.css', 'text/css; charset=utf-8'],
                 '/i18n.js': ['i18n.js', 'text/javascript; charset=utf-8'] };
// one script per window language, served from lang/
for (const code of ['enu', 'chs', 'fre', 'ger', 'ita', 'jpn', 'ptb', 'rus', 'spn']) STATIC['/lang/' + code + '.js'] = ['lang/' + code + '.js', 'text/javascript; charset=utf-8'];

function parseArgs(argv) {
  const o = { base: '/custom-shortcuts', dsmJson: '/usr/syno/etc/www/DSM.json' };
  for (let i = 0; i < argv.length; i++) {
    const k = argv[i];
    if (!k.startsWith('--')) throw new Error(`unexpected argument ${k}`);
    const name = k.slice(2).replace(/-([a-z])/g, (_, c) => c.toUpperCase());
    o[name] = argv[++i];
  }
  for (const req of ['socket', 'db', 'uiDir', 'baseConfig', 'web']) if (!o[req]) throw new Error(`--${req.replace(/[A-Z]/g, c => '-' + c.toLowerCase())} is required`);
  return o;
}

class HttpError extends Error { constructor(status, message) { super(message); this.status = status; } }

function createApp(opts) {
  const db = new DatabaseSync(opts.db);
  db.exec(`PRAGMA journal_mode=WAL; PRAGMA foreign_keys=ON;
    CREATE TABLE IF NOT EXISTS shortcuts(id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, descr TEXT NOT NULL DEFAULT '', url TEXT NOT NULL, audience TEXT NOT NULL DEFAULT 'admins');
    CREATE TABLE IF NOT EXISTS icons(shortcut_id INTEGER NOT NULL REFERENCES shortcuts(id) ON DELETE CASCADE, size INTEGER NOT NULL, png BLOB NOT NULL, PRIMARY KEY(shortcut_id,size));
    CREATE TABLE IF NOT EXISTS settings(key TEXT PRIMARY KEY, value TEXT NOT NULL);`);
  // databases from before a column existed
  const have = db.prepare('PRAGMA table_info(shortcuts)').all().map(c => c.name);
  if (!have.includes('audience')) db.exec("ALTER TABLE shortcuts ADD COLUMN audience TEXT NOT NULL DEFAULT 'admins'");
  if (!have.includes('hidden')) db.exec('ALTER TABLE shortcuts ADD COLUMN hidden INTEGER NOT NULL DEFAULT 0');          // hidden by the administrator
  if (!have.includes('container')) db.exec("ALTER TABLE shortcuts ADD COLUMN container TEXT NOT NULL DEFAULT ''");   // the Docker container it was added from
  const q = {
    list: db.prepare('SELECT id,title,descr,url,audience,hidden,container FROM shortcuts ORDER BY title COLLATE NOCASE,id'),
    one: db.prepare('SELECT id,title,descr,url,audience,hidden,container FROM shortcuts WHERE id=?'),
    count: db.prepare('SELECT COUNT(*) n FROM shortcuts'),
    ins: db.prepare('INSERT INTO shortcuts(title,descr,url,audience,hidden,container) VALUES(?,?,?,?,?,?)'),
    upd: db.prepare('UPDATE shortcuts SET title=?,descr=?,url=?,audience=?,hidden=?,container=? WHERE id=?'),
    setHidden: db.prepare('UPDATE shortcuts SET hidden=? WHERE id=?'),
    delAll: db.prepare('DELETE FROM shortcuts'),
    getSet: db.prepare('SELECT value FROM settings WHERE key=?'),
    putSet: db.prepare('INSERT OR REPLACE INTO settings(key,value) VALUES(?,?)'),
    del: db.prepare('DELETE FROM shortcuts WHERE id=?'),
    icons: db.prepare('SELECT size,png FROM icons WHERE shortcut_id=?'),
    icon: db.prepare('SELECT png FROM icons WHERE shortcut_id=? AND size=?'),
    putIcon: db.prepare('INSERT OR REPLACE INTO icons(shortcut_id,size,png) VALUES(?,?,?)'),
    delIcons: db.prepare('DELETE FROM icons WHERE shortcut_id=?'),
  };
  const tx = (fn) => { db.exec('BEGIN'); try { const r = fn(); db.exec('COMMIT'); return r; } catch (e) { db.exec('ROLLBACK'); throw e; } };

  // ---- settings and the "menu not updated yet" counter ----------------------------------------------------------------
  function settings() {
    const out = { ...DEFAULT_SETTINGS };
    for (const k of Object.keys(DEFAULT_SETTINGS)) { const r = q.getSet.get(k); if (r) out[k] = r.value === '1'; }
    return out;
  }
  function saveSettings(b) {
    if (!b || typeof b !== 'object' || Array.isArray(b)) throw new HttpError(400, 'JSON object expected');
    for (const k of Object.keys(b)) {
      if (!(k in DEFAULT_SETTINGS)) throw new HttpError(400, `unknown setting ${k}`);
      if (typeof b[k] !== 'boolean') throw new HttpError(400, `${k} must be true or false`);
    }
    tx(() => { for (const [k, v] of Object.entries(b)) q.putSet.run(k, v ? '1' : '0'); });
    return settings();
  }
  // DSM reads its menu only when the package starts. What the menu would contain right now is recomputed on every change
  // (regenerate); what DSM has is the first result after this process started. The difference is what is "pending", so a
  // change that is undone (hide, then show) is no longer pending.
  let baseline = null, current = new Map();
  const pendingDiff = () => {
    const added = [], changed = [], removed = [];
    if (baseline) {
      for (const [id, sig] of current) { if (!baseline.has(id)) added.push(id); else if (baseline.get(id) !== sig) changed.push(id); }
      for (const id of baseline.keys()) if (!current.has(id)) removed.push(id);
    }
    return { added, changed, removed, count: added.length + changed.length + removed.length };
  };

  // ---- DSM config + icon files ------------------------------------------------------------------------------
  function writeAtomic(file, data) {
    const tmp = `${file}.tmp${process.pid}`;
    fs.writeFileSync(tmp, data);
    fs.renameSync(tmp, file);
  }
  function regenerate() {
    const base = JSON.parse(fs.readFileSync(opts.baseConfig, 'utf8'));
    const imagesDir = path.join(opts.uiDir, 'images');
    fs.mkdirSync(imagesDir, { recursive: true });
    const urls = {}, wanted = new Set(), st = settings(), sigs = new Map();
    for (const r of q.list.all()) {
      if (!st.enabled || r.hidden) continue;   // not in the menu; its icons are tidied away below and rebuilt when it returns
      const have = new Map(q.icons.all(r.id).map(i => [i.size, i.png]));
      let icon = MANAGER_ICON;
      if (ICON_SIZES.every(s => have.has(s))) {
        for (const s of ICON_SIZES) { const n = `s${r.id}_${s}.png`; wanted.add(n); writeAtomic(path.join(imagesDir, n), have.get(s)); }
        icon = `images/s${r.id}_{0}.png`;
      }
      const shown = st.mark ? r.title + MARKER : r.title;
      sigs.set(r.id, crypto.createHash('sha1').update(JSON.stringify([shown, r.url, r.audience, icon])).update(Buffer.concat([...have.values()].map(b => Buffer.from(b)))).digest('hex'));
      urls[PREFIX + r.id] = { title: shown, desc: shown, type: 'url', url: r.url, icon, allUsers: true, grantPrivilege: 'all', advanceGrantPrivilege: true };
    }
    // DSM keeps showing the menu it loaded when the package started until the next restart, and that menu points at the
    // icon files of every shortcut it had then: those stay, even for one that was hidden or deleted since. The next
    // start no longer has them in its baseline and tidies them away.
    const inDsm = baseline || new Map();
    for (const f of fs.readdirSync(imagesDir)) {
      const m = /^s(\d+)_\d+\.png$/.exec(f);
      if (m && !wanted.has(f) && !inDsm.has(Number(m[1]))) fs.rmSync(path.join(imagesDir, f), { force: true });
    }
    const cfg = Object.keys(urls).length ? { ...base, '.url': urls } : base;
    writeAtomic(path.join(opts.uiDir, 'config'), JSON.stringify(cfg, null, 2) + '\n');
    current = sigs; if (!baseline) baseline = new Map(sigs);
  }

  // ---- validation -------------------------------------------------------------------------------------------
  function decodeIcons(icons) {
    if (icons === undefined || icons === null) return null;
    if (typeof icons !== 'object' || Array.isArray(icons)) throw new HttpError(400, 'icons must be an object of size -> PNG data URL');
    const out = new Map();
    for (const s of ICON_SIZES) {
      const v = icons[String(s)];
      const m = typeof v === 'string' && /^data:image\/png;base64,([A-Za-z0-9+/]+=*)$/.exec(v);
      if (!m) throw new HttpError(400, `icon ${s} must be a PNG data URL (all sizes ${ICON_SIZES.join(', ')} are required)`);
      const png = Buffer.from(m[1], 'base64');
      if (png.length > MAX_ICON) throw new HttpError(400, `icon ${s} is too large`);
      if (png.length < 8 || !png.subarray(0, 8).equals(PNG_SIG)) throw new HttpError(400, `icon ${s} is not a PNG`);
      out.set(s, png);
    }
    return out;
  }
  const SHORTCUT_FIELDS = ['title', 'comment', 'url', 'audience', 'hidden', 'icons', 'container'];
  const CONTAINER = /^[A-Za-z0-9][A-Za-z0-9_.-]{0,127}$/;   // what Docker accepts as a container name
  // strict: a field the server does not know is an error, not silently dropped (a misspelled "icon" for "icons" once
  // created a shortcut without its icon). Files being imported stay lenient so a newer export still loads.
  function parseShortcut(b, strict) {
    if (!b || typeof b !== 'object' || Array.isArray(b)) throw new HttpError(400, 'JSON object expected');
    if (strict === true) {
      const extra = Object.keys(b).filter(k => !SHORTCUT_FIELDS.includes(k));
      if (extra.length) throw new HttpError(400, `unknown field${extra.length > 1 ? 's' : ''}: ${extra.join(', ')} (expected ${SHORTCUT_FIELDS.join(', ')})`);
    }
    const bad = Rules.title(b.title) || Rules.url(b.url) || Rules.comment(b.comment);
    if (bad) throw new HttpError(400, bad);
    const title = b.title.trim(), url = b.url.trim(), comment = typeof b.comment === 'string' ? b.comment.trim() : '';
    if (b.audience !== undefined && b.audience !== 'admins' && b.audience !== 'everyone') throw new HttpError(400, 'audience must be admins or everyone');
    if (b.hidden !== undefined && typeof b.hidden !== 'boolean') throw new HttpError(400, 'hidden must be true or false');
    if (b.container !== undefined && b.container !== '' && !(typeof b.container === 'string' && CONTAINER.test(b.container))) throw new HttpError(400, 'container must be a Docker container name');
    return { title, comment: comment.trim(), url, audience: b.audience, hidden: b.hidden, container: b.container, icons: decodeIcons(b.icons) };
  }
  const storeIcons = (id, icons) => { q.delIcons.run(id); for (const [s, png] of icons) q.putIcon.run(id, s, png); };
  const dataUrl = (png) => 'data:image/png;base64,' + Buffer.from(png).toString('base64');
  function view(r) {
    const p = q.icon.get(r.id, 48);
    return { id: r.id, title: r.title, comment: r.descr, url: r.url, audience: r.audience, hidden: !!r.hidden, container: r.container || '', icon: p ? dataUrl(p.png) : null };
  }
  function create(sc) {
    if (q.count.get().n >= MAX_SHORTCUTS) throw new HttpError(400, `at most ${MAX_SHORTCUTS} shortcuts`);
    const id = Number(q.ins.run(sc.title, sc.comment, sc.url, sc.audience || 'admins', sc.hidden ? 1 : 0, sc.container || '').lastInsertRowid);
    if (sc.icons) storeIcons(id, sc.icons);
    return id;
  }

  // ---- DSM session check ------------------------------------------------------------------------------------
  const cache = new Map();
  function dsmTargets() {
    if (opts.dsmUrl) return [new URL(opts.dsmUrl)];
    let ports = { http: 5000, https: 5001 };
    try { const j = JSON.parse(fs.readFileSync(opts.dsmJson, 'utf8')); ports = { http: j.port || 5000, https: (j.ssl && j.ssl.port) || 5001 }; } catch { /* defaults */ }
    return [new URL(`https://127.0.0.1:${ports.https}`), new URL(`http://127.0.0.1:${ports.http}`)];
  }
  function dsmGet(target, headers) {
    return new Promise((resolve, reject) => {
      const mod = target.protocol === 'https:' ? https : http;
      const req = mod.request(new URL('/webapi/entry.cgi?api=SYNO.Core.Desktop.Initdata&method=get&version=1', target),
        { headers, rejectUnauthorized: false, timeout: 8000 }, (res) => {
          const chunks = [];
          res.on('data', c => chunks.push(c));
          res.on('end', () => { try { resolve(JSON.parse(Buffer.concat(chunks).toString('utf8'))); } catch (e) { reject(e); } });
        });
      req.on('timeout', () => req.destroy(new Error('DSM timeout')));
      req.on('error', reject);
      req.end();
    });
  }
  async function session(req) {
    const sid = /(?:^|;\s*)id=([A-Za-z0-9_\-+/=.]+)/.exec(req.headers.cookie || '');
    const token = String(req.headers['x-syno-token'] || '');
    if (!sid || !token || token.length > 200) return null;
    const key = crypto.createHash('sha256').update(sid[1] + '\0' + token).digest('hex');
    const hit = cache.get(key);
    if (hit && hit.until > Date.now()) return hit.value;
    let value = null, reached = false;
    for (const t of dsmTargets()) {
      try {
        const r = await dsmGet(t, { Cookie: `id=${sid[1]}`, 'X-SYNO-TOKEN': token });
        const s = r && r.data && r.data.Session;
        if (s && s.user) value = { user: String(s.user), isAdmin: s.is_admin === true, sid: sid[1], token };
        reached = true; break;
      } catch { /* try the next port */ }
    }
    if (!reached) throw new HttpError(503, 'DSM did not answer the session check');
    if (cache.size > 200) cache.clear();
    cache.set(key, { value, until: Date.now() + 5000 });
    return value;
  }

  // ---- export / import ------------------------------------------------------------------------------------------------
  function exportFile(rows) {
    const out = rows.map(r => {
      const icons = {}; for (const i of q.icons.all(r.id)) icons[String(i.size)] = dataUrl(i.png);
      return { title: r.title, comment: r.descr, url: r.url, audience: r.audience, hidden: r.hidden ? true : undefined, container: r.container || undefined, icons: Object.keys(icons).length === ICON_SIZES.length ? icons : undefined };
    });
    return { format: 'custom-shortcuts', schemaVersion: SCHEMA_VERSION, shortcuts: out };
  }
  // What an import would do, decided without changing anything. A shortcut is identified by its address (see urlKey).
  function planImport(list, mode) {
    const existing = new Map(mode === 'replace' ? [] : q.list.all().map(r => [Rules.urlKey(r.url), r]));
    const seen = new Set(), items = [];
    for (const sc of list) {
      const key = Rules.urlKey(sc.url);
      if (seen.has(key)) { items.push({ sc, action: 'skip', why: 'same address twice in the file' }); continue; }
      seen.add(key);
      const row = existing.get(key);
      if (!row) { items.push({ sc, action: 'new' }); continue; }
      if (mode === 'add') { items.push({ sc, action: 'skip', why: 'already exists' }); continue; }
      const sameIcons = !sc.icons || [...sc.icons].every(([s, png]) => { const c = q.icon.get(row.id, s); return c && Buffer.from(c.png).equals(png); });
      const same = row.title === sc.title && row.descr === sc.comment && (sc.audience === undefined || row.audience === sc.audience) && (sc.hidden === undefined || !!row.hidden === sc.hidden) && (sc.container === undefined || row.container === sc.container) && sameIcons;
      items.push({ sc, row, action: same ? 'same' : 'update' });
    }
    const finalCount = (mode === 'replace' ? 0 : q.count.get().n) + items.filter(i => i.action === 'new').length;
    if (finalCount > MAX_SHORTCUTS) throw new HttpError(400, `at most ${MAX_SHORTCUTS} shortcuts`);
    return { mode, items, removed: mode === 'replace' ? q.count.get().n : 0 };
  }
  function summary(plan, dryRun) {
    const t = (a) => plan.items.filter(i => i.action === a).map(i => i.sc.title);
    return { dryRun, mode: plan.mode, new: t('new'), updated: t('update'), unchanged: t('same'), skipped: plan.items.filter(i => i.action === 'skip').map(i => ({ title: i.sc.title, why: i.why })), removed: plan.removed };
  }

  // ---- what DSM already knows: reverse proxy rules and Docker containers (read-only) -------------------------------
  async function proxyRules(creds) {
    const r = await dsmPost(creds, { api: 'SYNO.Core.AppPortal.ReverseProxy', method: 'list', version: '1' });
    if (!r || r.success !== true || !r.data || !Array.isArray(r.data.entries)) throw new HttpError(502, 'DSM refused to list its reverse proxy rules');
    return r.data.entries.filter(e => e && e.frontend && e.frontend.fqdn).map(e => {
      const https = e.frontend.protocol === 1, port = Number(e.frontend.port) || (https ? 443 : 80);
      const host = String(e.frontend.fqdn).toLowerCase();
      const out = { id: String(e.UUID || ''), description: String(e.description || host), scheme: https ? 'https' : 'http', host, port, url: `${https ? 'https' : 'http'}://${host}${port === (https ? 443 : 80) ? '' : ':' + port}/` };
      // where the rule sends the traffic: a rule that points at this NAS (localhost) and a port is how a container is published
      if (e.backend && e.backend.fqdn) out.backend = { host: String(e.backend.fqdn).toLowerCase(), port: Number(e.backend.port) || 0, https: e.backend.protocol === 1 };
      return out;
    });
  }
  const LOOPBACK = new Set(['localhost', '127.0.0.1', '::1', '[::1]', '0.0.0.0']);
  // Docker containers and the ports they publish. For each port: the reverse proxy addresses that lead to it, and (when none
  // does) whether a web page answers there, so services without a web page can be told apart. The list call says nothing about
  // ports, so every container is read once more (a few at a time).
  const ICON_LABEL = /(^|[._-])(icon|logo)($|[._-])/i;
  async function dockerServices(creds) {
    const listed = await dsmPost(creds, { api: 'SYNO.Docker.Container', method: 'list', version: '1', limit: '-1', offset: '0', type: 'all' });
    if (!listed || listed.success !== true || !listed.data || !Array.isArray(listed.data.containers)) return { available: false };
    let rules = [], proxyOk = true;
    try { rules = await proxyRules(creds); } catch { proxyOk = false; }
    const named = listed.data.containers.filter(c => c && typeof c.name === 'string' && /^[A-Za-z0-9][A-Za-z0-9_.-]*$/.test(c.name));
    const out = new Array(named.length);
    let next = 0;
    const worker = async () => {
      while (next < named.length) {
        const i = next++, c = named[i], running = c.status === 'running';
        let bindings = [], host = false;
        try {
          const d = await dsmPost(creds, { api: 'SYNO.Docker.Container', method: 'get', version: '1', name: c.name });
          const prof = (d && d.success === true && d.data && d.data.profile) || {};
          bindings = Array.isArray(prof.port_bindings) ? prof.port_bindings : [];
          host = prof.use_host_network === true || prof.network_mode === 'host';
        } catch { /* the container is listed without ports */ }
        const seen = new Set(), ports = [];
        for (const b of bindings) {
          const port = Number(b && b.host_port);
          if (!Number.isInteger(port) || port < 1 || port > 65535 || (b.type && b.type !== 'tcp') || seen.has(port)) continue;
          seen.add(port);
          const via = rules.filter(r => r.backend && r.backend.port === port && LOOPBACK.has(r.backend.host));
          ports.push({ port, container: Number(b.container_port) || 0, proxy: via.map(r => ({ url: r.url, description: r.description })), scheme: via.some(r => r.backend.https) ? 'https' : 'http', web: via.length ? true : null });
        }
        await Promise.all(ports.filter(p => p.web === null && running).map(async (p) => { const r = await Net.probeWeb(p.port); p.web = r.web; p.scheme = r.scheme; }));
        // an icon the image's author points to (a label such as "icon" or "logo" that holds a web address)
        let icon = '';
        for (const [k, v] of Object.entries(c.Labels || c.labels || {})) if (ICON_LABEL.test(k) && typeof v === 'string' && !Rules.url(v.trim())) { icon = v.trim(); break; }
        out[i] = { name: c.name, image: String(c.image || c.Image || ''), running, hostNetwork: host, icon, ports };
      }
    };
    await Promise.all(Array.from({ length: 6 }, worker));
    return { available: true, proxyOk, containers: out };
  }

  // ---- who may launch each shortcut -------------------------------------------------------------------------------
  // DSM hides an app until a privilege rule allows it. For packages DSM creates those rules at install time, but
  // shortcuts are added later, so the backend asks DSM (as the administrator who is making the change) to set them.
  const appId = (id) => PREFIX + id;
  const ENTITY = { admins: { entity_type: 'group', entity_name: 'administrators' }, everyone: { entity_type: 'everyone', entity_name: 'everyone' } };
  function dsmPost(creds, params) {
    return new Promise((resolve, reject) => {
      const body = new URLSearchParams(params).toString();
      const attempt = (targets) => {
        const t = targets.shift();
        if (!t) return reject(new HttpError(503, 'DSM did not answer'));
        const mod = t.protocol === 'https:' ? https : http;
        const r = mod.request(new URL('/webapi/entry.cgi', t), { method: 'POST', rejectUnauthorized: false, timeout: 15000,
          headers: { Cookie: `id=${creds.sid}`, 'X-SYNO-TOKEN': creds.token, 'Content-Type': 'application/x-www-form-urlencoded', 'Content-Length': Buffer.byteLength(body) } }, (res) => {
          const chunks = [];
          res.on('data', c => chunks.push(c));
          res.on('end', () => { try { resolve(JSON.parse(Buffer.concat(chunks).toString('utf8'))); } catch { reject(new HttpError(502, 'unreadable answer from DSM')); } });
        });
        r.on('timeout', () => r.destroy(new Error('timeout')));
        r.on('error', () => attempt(targets));
        r.end(body);
      };
      attempt(dsmTargets());
    });
  }
  async function ruleCall(creds, method, rules) {
    if (!rules.length) return;
    const r = await dsmPost(creds, { api: 'SYNO.Core.AppPriv.Rule', method, version: '1', rules: JSON.stringify(rules) });
    if (!r || r.success !== true) throw new HttpError(502, `DSM refused to ${method} app privileges (${r && r.error ? 'error ' + r.error.code : 'no answer'})`);
  }
  // Which of our shortcuts currently have a rule for this entity (DSM logs every set/delete it is sent, even a no-op, so
  // only the differences are sent: opening the window must not fill Log Center).
  async function currentRules(creds, entity) {
    const r = await dsmPost(creds, { api: 'SYNO.Core.AppPriv.Rule', method: 'get', version: '1', entity_type: entity.entity_type, entity_name: entity.entity_name });
    if (!r || r.success !== true || !r.data || !Array.isArray(r.data.rules)) throw new HttpError(502, 'DSM refused to read app privileges');
    return new Set(r.data.rules.filter(x => x && Array.isArray(x.allow_ip) && x.allow_ip.includes('0.0.0.0')).map(x => x.app_id));
  }
  // grant: [{id, audience}] end up with exactly one rule (the other is removed); gone: [id] lose both
  async function applyPrivileges(creds, grant, gone = []) {
    const have = { admins: await currentRules(creds, ENTITY.admins), everyone: await currentRules(creds, ENTITY.everyone) };
    const del = [], set = [];
    for (const g of grant) {
      const other = g.audience === 'everyone' ? 'admins' : 'everyone';
      if (have[other].has(appId(g.id))) del.push({ ...ENTITY[other], app_id: appId(g.id) });
      if (!have[g.audience].has(appId(g.id))) set.push({ ...ENTITY[g.audience], app_id: appId(g.id), allow_ip: ['0.0.0.0'] });
    }
    for (const id of gone) for (const [k, e] of Object.entries(ENTITY)) if (have[k].has(appId(id))) del.push({ ...e, app_id: appId(id) });
    await ruleCall(creds, 'delete', del);
    await ruleCall(creds, 'set', set);
  }
  // DSM 7 gives packages no root access, so nothing can fix the rules while the package is installed, stopped or removed.
  // The first time an administrator opens the page after each start, line the rules up with the saved shortcuts: put back
  // missing ones (a reinstall that kept the data) and remove ones whose shortcut no longer exists (an uninstall that
  // erased it, or a delete made while the package was not running).
  let reconciled = false;
  async function reconcileRules(creds) {
    const rows = q.list.all(), known = new Set(rows.map(r => r.id)), stale = new Set();
    for (const e of Object.values(ENTITY)) {
      for (const app of await currentRules(creds, e)) {
        const m = /^SYNO\.SDS\.CustomShortcuts\.S(\d+)$/.exec(app);
        if (m && !known.has(Number(m[1]))) stale.add(Number(m[1]));
      }
    }
    await applyPrivileges(creds, rows.map(r => ({ id: r.id, audience: r.audience })), [...stale]);
  }
  const grantsFor = (ids) => ids.map(id => ({ id, audience: q.one.get(id).audience }));

  // ---- HTTP -------------------------------------------------------------------------------------------------
  const json = (res, status, body) => {
    const data = JSON.stringify(body);
    res.writeHead(status, { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff' });
    res.end(data);
  };
  function readBody(req) {
    return new Promise((resolve, reject) => {
      if (!/^application\/json\b/i.test(req.headers['content-type'] || '')) return reject(new HttpError(415, 'Content-Type must be application/json'));
      const chunks = []; let n = 0;
      req.on('data', (c) => { n += c.length; if (n > MAX_BODY) { reject(new HttpError(413, 'request too large')); req.destroy(); } else chunks.push(c); });
      req.on('end', () => { try { resolve(JSON.parse(Buffer.concat(chunks).toString('utf8') || 'null')); } catch { reject(new HttpError(400, 'invalid JSON')); } });
      req.on('error', reject);
    });
  }
  function serveStatic(res, file, type) {
    let data;
    try { data = fs.readFileSync(path.join(opts.web, file)); } catch { throw new HttpError(404, 'not found'); }
    res.writeHead(200, { 'Content-Type': type, 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff', 'Referrer-Policy': 'no-referrer',
      'Content-Security-Policy': "default-src 'none'; script-src 'self'; style-src 'self'; img-src 'self' data:; connect-src 'self'; frame-ancestors 'self'; base-uri 'none'; form-action 'none'" });
    res.end(data);
  }
  async function handle(req, res) {
    const url = new URL(req.url, 'http://x');
    let p = url.pathname;
    if (opts.base && (p === opts.base || p.startsWith(opts.base + '/'))) p = p.slice(opts.base.length) || '/';
    else throw new HttpError(404, 'not found');
    if (!p.startsWith('/api/')) {
      if (req.method !== 'GET' && req.method !== 'HEAD') throw new HttpError(405, 'method not allowed');
      const s = STATIC[p];
      if (!s) throw new HttpError(404, 'not found');
      return serveStatic(res, s[0], s[1]);
    }
    const sess = await session(req);
    if (!sess) throw new HttpError(401, 'not signed in to DSM');
    if (p === '/api/me' && req.method === 'GET') {
      if (sess.isAdmin && !reconciled) { reconciled = true; try { await reconcileRules(sess); } catch { reconciled = false; } }
      return json(res, 200, { user: sess.user, isAdmin: sess.isAdmin });
    }
    if (!sess.isAdmin) throw new HttpError(403, 'DSM administrator required');

    if (p === '/api/shortcuts/delete' && req.method === 'POST') {   // the selected ones in one go: one pass over DSM's rules instead of one per shortcut
      const b = await readBody(req);
      if (!b || !Array.isArray(b.ids) || b.ids.length < 1 || b.ids.length > 5000 || !b.ids.every(i => Number.isInteger(i) && i > 0)) throw new HttpError(400, 'ids (a list of shortcut numbers) expected');
      const gone = [...new Set(b.ids)].filter(id => q.one.get(id));
      tx(() => { for (const id of gone) q.del.run(id); }); if (gone.length) { regenerate(); await applyPrivileges(sess, [], gone); }
      return json(res, 200, { deleted: gone.length });
    }
    if (p === '/api/shortcuts' && req.method === 'GET') return json(res, 200, q.list.all().map(view));
    if (p === '/api/shortcuts' && req.method === 'POST') {
      const sc = parseShortcut(await readBody(req), true);
      const id = tx(() => create(sc)); regenerate();
      await applyPrivileges(sess, grantsFor([id]));
      return json(res, 201, { id });
    }
    const m = /^\/api\/shortcuts\/(\d{1,9})$/.exec(p);
    if (m) {
      const id = Number(m[1]);
      if (!q.one.get(id)) throw new HttpError(404, 'no such shortcut');
      if (req.method === 'PUT') {
        const sc = parseShortcut(await readBody(req), true);
        const cur = q.one.get(id);
        tx(() => { q.upd.run(sc.title, sc.comment, sc.url, sc.audience || cur.audience, sc.hidden === undefined ? cur.hidden : (sc.hidden ? 1 : 0), sc.container === undefined ? cur.container : sc.container, id); if (sc.icons) storeIcons(id, sc.icons); }); regenerate();
        await applyPrivileges(sess, grantsFor([id]));
        return json(res, 200, { id });
      }
      if (req.method === 'PATCH') {   // show or hide one shortcut without touching anything else
        const b = await readBody(req);
        if (!b || typeof b.hidden !== 'boolean') throw new HttpError(400, 'hidden (true or false) expected');
        q.setHidden.run(b.hidden ? 1 : 0, id); regenerate();
        return json(res, 200, { id, hidden: b.hidden });
      }
      if (req.method === 'DELETE') { tx(() => q.del.run(id)); regenerate(); await applyPrivileges(sess, [], [id]); return json(res, 200, { id }); }
    }
    if (p === '/api/settings') {
      if (req.method === 'GET') return json(res, 200, settings());
      if (req.method === 'PUT') {
        const before = settings(), now = saveSettings(await readBody(req));
        if (before.enabled !== now.enabled || before.mark !== now.mark) regenerate();
        return json(res, 200, now);
      }
    }
    if (p === '/api/fetch' && req.method === 'POST') {   // read a page for a title, a comment and an icon; only when the administrator asks
      const b = await readBody(req);
      const bad = b && (Rules.url(b.url) || (b.via !== undefined && Rules.url(b.via)) || (b.iconUrl !== undefined && Rules.url(b.iconUrl)) || (b.quick !== undefined && typeof b.quick !== 'boolean'));
      if (!b || bad) throw new HttpError(400, bad || 'address expected');
      // via: where the NAS reads the page from when the address itself is not reachable from the NAS (a docker service is
      // read on its own port, whatever domain it is published under)
      try { return json(res, 200, await Promise.race([Net.fetchFromAddress((b.via || b.url).trim(), { iconUrl: b.iconUrl ? b.iconUrl.trim() : '', quick: b.quick === true, hostOf: b.via ? b.url.trim() : '' }), new Promise((_, no) => setTimeout(() => no(new Error('timed out')), 20000).unref())])); }
      catch (e) { throw new HttpError(502, `could not read ${b.url.trim()} (${e && (e.code || e.message) || 'no answer'})`); }
    }
    if (p === '/api/proxy' && req.method === 'GET') return json(res, 200, { rules: await proxyRules(sess) });    // DSM's own reverse proxy rules, read-only
    if (p === '/api/docker' && req.method === 'GET') return json(res, 200, await dockerServices(sess));
    if (p === '/api/menu' && req.method === 'GET') { const d = pendingDiff(); return json(res, 200, { pending: d.count, fresh: d.added }); }   // changes saved but not yet in DSM's menu
    if (p === '/api/visibility' && req.method === 'POST') {   // show all / hide all (or a chosen set) in one step
      const b = await readBody(req);
      if (!b || typeof b.hidden !== 'boolean') throw new HttpError(400, 'hidden (true or false) expected');
      let ids = q.list.all().map(r => r.id);
      if (b.ids !== undefined) { if (!Array.isArray(b.ids) || !b.ids.every(Number.isInteger)) throw new HttpError(400, 'ids must be a list of numbers'); const want = new Set(b.ids); ids = ids.filter(i => want.has(i)); }
      tx(() => { for (const id of ids) { q.setHidden.run(b.hidden ? 1 : 0, id); } });
      regenerate();
      return json(res, 200, { changed: ids.length });
    }
    if (p === '/api/export' && req.method === 'GET') {
      let rows = q.list.all();
      const want = url.searchParams.get('ids');
      if (want !== null) { const set = new Set(want.split(',').filter(Boolean).map(Number)); rows = rows.filter(r => set.has(r.id)); }
      return json(res, 200, exportFile(rows));
    }
    if (p === '/api/import' && req.method === 'POST') {
      const b = await readBody(req);
      if (!b || b.format !== 'custom-shortcuts' || !Array.isArray(b.shortcuts)) throw new HttpError(400, 'not a Custom Shortcuts export');
      if (!Number.isInteger(b.schemaVersion) || b.schemaVersion < 1) throw new HttpError(400, 'export file has no valid schemaVersion');
      if (b.schemaVersion > SCHEMA_VERSION) throw new HttpError(400, `export file uses schema ${b.schemaVersion}; this version understands up to ${SCHEMA_VERSION}. Update Custom Shortcuts and try again`);
      const mode = b.mode === undefined ? 'add' : b.mode;
      if (!['add', 'upsert', 'replace'].includes(mode)) throw new HttpError(400, 'mode must be add, upsert or replace');
      const list = b.shortcuts.map(parseShortcut);
      const plan = planImport(list, mode);
      if (b.dryRun === true) return json(res, 200, summary(plan, true));
      const gone = mode === 'replace' ? q.list.all().map(r => r.id) : [];
      const ids = tx(() => {
        if (mode === 'replace') q.delAll.run();
        const touched = [];
        for (const it of plan.items) {
          if (it.action === 'new') { touched.push(create(it.sc)); }
          else if (it.action === 'update') { const c = it.row; q.upd.run(it.sc.title, it.sc.comment, c.url, it.sc.audience || c.audience, it.sc.hidden === undefined ? c.hidden : (it.sc.hidden ? 1 : 0), it.sc.container === undefined ? c.container : it.sc.container, c.id); if (it.sc.icons) storeIcons(c.id, it.sc.icons); touched.push(c.id); }
        }
        return touched;
      });
      regenerate();
      await applyPrivileges(sess, grantsFor(ids), gone.filter(g => !ids.includes(g)));
      return json(res, 200, { ...summary(plan, false), imported: plan.items.filter(i => i.action === 'new').length });
    }
    if (p === '/api/sync' && req.method === 'POST') {   // re-apply every rule: heals shortcuts whose rule was lost
      const ids = q.list.all().map(r => r.id);
      await applyPrivileges(sess, grantsFor(ids));
      return json(res, 200, { synced: ids.length });
    }
    throw new HttpError(404, 'not found');
  }

  const server = http.createServer((req, res) => {
    handle(req, res).catch((e) => {
      if (res.headersSent) return res.destroy();
      if (e instanceof HttpError) return json(res, e.status, { error: e.message });
      console.error('error:', e && e.stack || e);
      json(res, 500, { error: 'internal error' });
    });
  });
  return { server, regenerate, close: () => { server.close(); db.close(); } };
}

if (require.main === module) {
  // Files this process creates are group-readable at most; the socket itself is set to 0660 below.
  process.umask(0o022);
  const opts = parseArgs(process.argv.slice(2));
  const app = createApp(opts);
  app.regenerate();
  fs.rmSync(opts.socket, { force: true });
  app.server.listen(opts.socket, () => {
    fs.chmodSync(opts.socket, 0o660); // owner and group only: the service directory is group http (nginx), so other local users cannot connect; the API also needs a DSM administrator session
    console.log(`listening on ${opts.socket}`);
  });
  for (const sig of ['SIGTERM', 'SIGINT']) process.on(sig, () => { app.close(); process.exit(0); });
}

module.exports = { createApp, parseArgs, ICON_SIZES };
