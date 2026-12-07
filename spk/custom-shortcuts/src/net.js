'use strict';
// Outbound requests made by the package on behalf of an administrator: "fetch from address".
// It talks to addresses the administrator typed, so private and local addresses are allowed on purpose. What keeps this
// safe is what the requests can do: http and https only, a short timeout, a byte limit, a few redirects at most, no
// cookies or credentials, and nothing is ever sent anywhere except the address itself.

const http = require('node:http');
const https = require('node:https');
const Rules = require('./web/validate.js');

const UA = 'Custom-Shortcuts/1 (+https://github.com/mattcarvercom/custom-shortcuts-spk)';

function request(urlStr, { method = 'GET', timeout = 5000, accept = '*/*', host = '' } = {}, onResponse) {
  return new Promise((resolve, reject) => {
    let u;
    try { u = new URL(urlStr); } catch { return reject(new Error('invalid address')); }
    if (u.protocol !== 'http:' && u.protocol !== 'https:') return reject(new Error('only http and https addresses are allowed'));
    const mod = u.protocol === 'https:' ? https : http;
    let done = false;
    const finish = (fn, v) => { if (done) return; done = true; clearTimeout(timer); fn(v); };
    const req = mod.request(u, { method, agent: false, rejectUnauthorized: false, headers: { 'User-Agent': UA, Accept: accept, Connection: 'close', ...(host ? { Host: host } : {}) } }, (res) => {
      Promise.resolve(onResponse(res, req)).then(v => finish(resolve, v), e => finish(reject, e));
    });
    const timer = setTimeout(() => { req.destroy(new Error('timed out')); }, timeout);
    req.on('error', (e) => finish(reject, e));
    req.end();
  });
}

const reasonOf = (e) => (e && (e.code || e.message)) ? String(e.code || e.message).slice(0, 80) : 'no answer';

// GET with a few redirects and a byte limit; resolves { url, status, type, body } or rejects.
async function getBytes(url, { max = 512 * 1024, timeout = 6000, redirects = 3, accept, host = '' } = {}) {
  let cur = url;
  const first = new URL(url).host;
  for (let hop = 0; hop <= redirects; hop++) {
    // host: the name to send as Host while the address itself is only the way there (a container's port on this NAS); only for that address
    const r = await request(cur, { timeout, accept, host: new URL(cur).host === first ? host : '' }, (res) => new Promise((resolve, reject) => {
      const loc = res.headers.location;
      if ([301, 302, 303, 307, 308].includes(res.statusCode) && loc) { res.destroy(); return resolve({ redirect: new URL(loc, cur).toString() }); }
      const chunks = []; let n = 0;
      res.on('data', (c) => { n += c.length; if (n > max) { res.destroy(); resolve({ status: res.statusCode, type: String(res.headers['content-type'] || ''), body: Buffer.concat(chunks).subarray(0, max), truncated: true }); } else chunks.push(c); });
      res.on('end', () => resolve({ status: res.statusCode, type: String(res.headers['content-type'] || ''), body: Buffer.concat(chunks) }));
      res.on('error', reject);
    }));
    if (r.redirect) { cur = r.redirect; continue; }
    return { url: cur, ...r };
  }
  throw new Error('too many redirects');
}

// ---- reading a page ----------------------------------------------------------------------------------------------
const ENT = { amp: '&', lt: '<', gt: '>', quot: '"', apos: "'", nbsp: ' ' };
function decode(s) {
  return String(s).replace(/&(#x[0-9a-f]+|#\d+|[a-z]+);/gi, (m, e) => {
    if (e[0] === '#') { const n = e[1].toLowerCase() === 'x' ? parseInt(e.slice(2), 16) : parseInt(e.slice(1), 10); return n > 0 && n < 0x110000 ? String.fromCodePoint(n) : ''; }
    return ENT[e.toLowerCase()] !== undefined ? ENT[e.toLowerCase()] : m;
  });
}
function attrs(tag) {
  const out = {}, re = /([a-zA-Z_:][-a-zA-Z0-9_:.]*)\s*=\s*("([^"]*)"|'([^']*)'|([^\s"'>]+))/g;
  let m; while ((m = re.exec(tag))) out[m[1].toLowerCase()] = decode(m[3] !== undefined ? m[3] : m[4] !== undefined ? m[4] : m[5]);
  return out;
}
// text that is safe to put in a form: no markup, no control or invisible characters, within the limits (or '')
const HIDDEN_ALL = new RegExp(Rules.HIDDEN.source, 'g');
function clean(text, kind) {
  let v = decode(String(text || '')).replace(/<[^>]*>/g, ' ');
  v = v.replace(HIDDEN_ALL, ' ').replace(/[<>]/g, '').replace(/\s+/g, ' ').trim();
  const max = Rules.LIMITS[kind];
  if (v.length > max) v = v.slice(0, max - 1).trimEnd() + '…';
  return (kind === 'title' ? Rules.title(v) : Rules.comment(v)) ? '' : v;
}
const GENERIC_TITLE = /^(log ?in|sign ?in|sign in|login|welcome|home|index|untitled|loading\.*|just a moment\.*|redirecting\.*|(\d{3} )?(forbidden|unauthorized|not found|bad request|method not allowed|service unavailable|bad gateway|gateway time-?out|internal server error)( \(\d{3}\))?|error( \d{3})?|authentication required)$/i;
const LOGIN_PATH = /\/(log-?in|sign-?in|auth|oauth2?|sso|account\/login|session\/new)(\/|$|\?)/i;
// "Page - Site name": keep the segment that names the host, else the first one
function trimTitle(raw, host) {
  const parts = String(raw).split(/\s+[|–—·:]\s+|\s+-\s+|\s+::\s+/).map(x => x.trim()).filter(Boolean);
  if (parts.length < 2) return String(raw).trim();
  const label = String(host || '').toLowerCase().replace(/^www\./, '').split('.')[0];
  const named = label.length > 2 && parts.find(p => p.toLowerCase().includes(label));
  return named || parts[0];
}
function sizeOf(sizes, type, href) {
  let best = 0;
  for (const m of String(sizes || '').matchAll(/(\d+)\s*x\s*(\d+)/gi)) best = Math.max(best, Math.min(+m[1], +m[2]));
  if (!best && /any/i.test(String(sizes || ''))) best = 512;
  if (!best && (/svg/i.test(type || '') || /\.svg(\?|$)/i.test(href))) best = 512;
  return best;
}
function iconCandidates(html, base, manifest) {
  const out = [];
  const add = (href, sizes, type, source) => { try { const u = new URL(href, base).toString(); if (/^https?:/i.test(u)) out.push({ url: u, size: sizeOf(sizes, type, href), source }); } catch { /* bad href */ } };
  if (manifest && Array.isArray(manifest.icons)) for (const i of manifest.icons) if (i && typeof i.src === 'string') add(i.src, i.sizes, i.type, 'manifest');
  for (const tag of html.match(/<link\b[^>]*>/gi) || []) {
    const a = attrs(tag), rel = String(a.rel || '').toLowerCase().split(/\s+/);
    if (!a.href) continue;
    if (rel.includes('apple-touch-icon') || rel.includes('apple-touch-icon-precomposed')) add(a.href, a.sizes || '180x180', a.type, 'apple-touch-icon');
    else if (rel.includes('icon')) add(a.href, a.sizes, a.type, 'link icon');
  }
  add('/favicon.ico', '', 'image/x-icon', 'favicon.ico');
  // biggest first; ties keep the order found (manifest, apple-touch, link, favicon.ico)
  return out.map((c, i) => ({ ...c, i })).sort((a, b) => (b.size - a.size) || (a.i - b.i)).filter((c, i, all) => all.findIndex(x => x.url === c.url) === i);
}
function sniffImage(buf, type) {
  if (buf.length < 8) return null;
  if (buf.subarray(0, 8).equals(Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]))) return 'image/png';
  if (buf[0] === 0xff && buf[1] === 0xd8) return 'image/jpeg';
  if (buf.subarray(0, 3).toString() === 'GIF') return 'image/gif';
  if (buf.subarray(0, 4).toString() === 'RIFF' && buf.subarray(8, 12).toString() === 'WEBP') return 'image/webp';
  if (buf[0] === 0 && buf[1] === 0 && buf[2] === 1 && buf[3] === 0) return 'image/x-icon';
  if (/svg/i.test(type) || /^\s*(<\?xml|<svg)/i.test(buf.subarray(0, 300).toString('utf8'))) return /<svg[\s>]/i.test(buf.subarray(0, 4096).toString('utf8')) ? 'image/svg+xml' : null;
  return null;
}
function pngWidth(buf) { return buf.length > 24 ? buf.readUInt32BE(16) : 0; }

// One request for the page, then at most a few more for the manifest and the icon. Everything it finds is a suggestion.
// The page is the one thing that must answer. The manifest and the icon are extras: together they get a fixed time budget,
// so a site that never sends them still returns its title and comment.
const within = (promise, ms) => Promise.race([promise, new Promise((resolve) => setTimeout(() => resolve(undefined), Math.max(ms, 0)).unref())]);
// iconUrl: an icon the caller already knows (the icon label of a Docker image); it is tried first, and it is still returned when the page itself does not answer.
async function fetchFromAddress(address, { budget = 9000, iconUrl = '', quick = false, hostOf = '' } = {}) {
  // hostOf: the address people use for this page. When the page is read through another address (a container's own port on this
  // NAS), its host is sent as Host, so a server that only answers to its own name (Django's allowed hosts, a virtual host) still answers.
  let hostHdr = '';
  try { if (hostOf) hostHdr = new URL(hostOf).host; } catch { /* none */ }
  const via = new URL(address).host;
  const getBytesH = (u, o = {}) => getBytes(u, { ...o, host: hostHdr && new URL(u).host === via ? hostHdr : '' });
  if (quick) budget = 3000;   // many addresses at once: a short wait for each one
  const notes = [];
  let deadline = Infinity;
  let page;
  try { page = await getBytesH(address, { accept: 'text/html,application/xhtml+xml;q=0.9,*/*;q=0.5', max: 512 * 1024, timeout: quick ? 3500 : 6000 }); }
  catch (e) {
    if (!iconUrl) throw e;
    const only = await getBytes(iconUrl, { max: 1024 * 1024, timeout: 5000, accept: 'image/*,*/*;q=0.5' }).catch(() => null);
    const type = only && only.status === 200 && !only.truncated ? sniffImage(only.body, only.type) : null;
    if (!type) throw e;
    return { title: '', comment: '', icon: { dataUrl: `data:${type};base64,${only.body.toString('base64')}`, type, size: type === 'image/png' ? pngWidth(only.body) : 0, source: 'image label' }, notes: [], finalUrl: address };
  }
  const html = page.body.toString('utf8');
  const host = new URL(page.url).hostname;
  deadline = Date.now() + budget;
  let manifest = null;
  for (const tag of html.match(/<link\b[^>]*>/gi) || []) {
    const a = attrs(tag);
    if (/\bmanifest\b/i.test(a.rel || '') && a.href) {
      try { const m = await within(getBytesH(new URL(a.href, page.url).toString(), { max: 128 * 1024, timeout: 4000, accept: 'application/manifest+json,application/json,*/*;q=0.5' }), Math.min(4000, deadline - Date.now())); if (m) manifest = JSON.parse(m.body.toString('utf8')); } catch { /* no usable manifest */ }
      break;
    }
  }
  const loginish = LOGIN_PATH.test(new URL(page.url).pathname + new URL(page.url).search);
  let title = '', comment = '';
  const errPage = page.status >= 400;   // an error page's title and description say nothing about the site
  if (errPage) notes.push('The address answered with an error (' + page.status + '), so no title was suggested.');
  const rawTitle = (manifest && (manifest.name || manifest.short_name)) || (errPage ? '' : ((/<title[^>]*>([\s\S]*?)<\/title>/i.exec(html) || [])[1] || ''));
  if (rawTitle) {
    const t = clean(manifest && (manifest.name || manifest.short_name) ? rawTitle : trimTitle(decode(rawTitle).replace(/\s+/g, ' '), host), 'title');
    if (t && !GENERIC_TITLE.test(t) && !(loginish && !manifest)) title = t;
  }
  if (!title && loginish) notes.push('The address leads to a sign-in page, so no title was suggested.');
  let desc = manifest && manifest.description;
  if (!desc) for (const tag of html.match(/<meta\b[^>]*>/gi) || []) { const a = attrs(tag); if (/^(description|og:description)$/i.test(a.name || a.property || '') && a.content) { desc = a.content; break; } }
  if (desc && !loginish && !errPage) comment = clean(desc, 'comment');
  // the candidates are tried together and the first one (biggest first) that really is an image wins
  let icon = null, slow = false;
  const tryIcon = async (c) => {
    const r = await getBytesH(c.url, { max: 1024 * 1024, timeout: 5000, accept: 'image/*,*/*;q=0.5' });
    if (r.status !== 200 || r.truncated) return null;
    const type = sniffImage(r.body, r.type);
    if (!type) return null;
    const size = type === 'image/png' ? pngWidth(r.body) || c.size : c.size;
    return { dataUrl: `data:${type};base64,${r.body.toString('base64')}`, type, size, source: c.source };
  };
  const cands = iconCandidates(html, page.url, manifest).slice(0, 4);
  if (iconUrl) cands.unshift({ url: iconUrl, size: 0, source: 'image label' });   // listed first: the image's own icon wins when it is a real image
  const tries = cands.map((c) => tryIcon(c).catch(() => null));
  const settled = await within(Promise.all(tries), deadline - Date.now());
  if (settled === undefined) slow = true;
  else icon = settled.find(Boolean) || null;
  if (slow) {   // out of time: take the best one that already arrived, in order
    const done = await Promise.all(tries.map((p) => within(p, 0)));
    icon = done.find(Boolean) || null;
  }
  if (!icon) notes.push(slow ? 'The icon took too long to load.' : 'No usable icon was found at this address.');
  return { title, comment, icon, notes, finalUrl: page.url };
}

// Does a web page answer on this port? Headers only, loopback, short timeout. true: a page, a redirect or a sign-in challenge (only
// web servers send those); false: no web page, whether it answers with data (JSON, plain text: an API or MCP service), with
// something else (SSH, a database) or not at all. scheme says which of http and https answered.
async function probeWeb(port, { timeout = 2500 } = {}) {
  const look = (scheme) => request(`${scheme}://127.0.0.1:${port}/`, { timeout, accept: 'text/html,*/*;q=0.5' }, (res) => {
    const type = String(res.headers['content-type'] || '').toLowerCase(), code = res.statusCode;
    res.destroy();
    const web = /text\/html|application\/xhtml/.test(type) || [301, 302, 303, 307, 308].includes(code) || (code === 401 && !!res.headers['www-authenticate']);
    return { web, scheme, status: code };
  });
  try { return await look('http'); }
  catch (e) {
    // a TLS-only service answers a plain request with a reset or garbage: try https before giving up
    if (e && /ECONNRESET|HPE_|socket hang up|EPROTO/.test(String(e.code || e.message))) { try { return await look('https'); } catch { /* no */ } }
    return { web: false, scheme: 'http', status: 0 };
  }
}

module.exports = { probeWeb, fetchFromAddress, getBytes, iconCandidates, trimTitle, clean, attrs, sniffImage };
