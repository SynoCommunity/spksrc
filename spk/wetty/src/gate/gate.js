'use strict';
// WeTTY gate: puts a DSM session check in front of WeTTY.
//
// DSM's nginx proxies /wetty to this process (the public unix socket) and has no way to ask "is this caller signed in
// to DSM?" itself. The gate asks Synology's own session helper (authenticate.cgi, the one DSM web apps use) before
// anything reaches WeTTY, so a caller who is not signed in to DSM cannot make WeTTY start an ssh process at all.
// WeTTY itself runs as a child of the gate on a private socket that only the package user can reach.
//
//   usage: node gate.js --listen PUBLIC.sock --backend PRIVATE.sock [options] -- COMMAND [ARGS...]
//
// How a caller gets in:
//   * The DSM window asks for the page with its DSM cookies and an X-SYNO-TOKEN header. The gate runs authenticate.cgi
//     with those and the client address nginx reports (X-Real-IP; DSM sessions are bound to that address). If DSM
//     answers with a user name, the gate creates an opaque session cookie (HttpOnly, path /wetty) and forwards the
//     request with Remote-User set to that verified name.
//   * Later requests (the page, the websocket) carry the gate cookie and the DSM cookies. The gate re-checks with DSM
//     every RECHECK_MS using the token it kept in memory, and re-checks open websockets every WS_RECHECK_MS, so a DSM
//     logout or an expired DSM session ends WeTTY access within minutes.
//   * Anything else is answered 403 (not signed in) or 503 (cannot verify) and never reaches WeTTY. The gate fails
//     closed: a missing, crashing or slow authenticate.cgi means no new connections.
// Cookies, tokens and sessions are kept in memory only and never logged.
//
// The session check itself is the one DSM web apps use; spk/gentoo-chroot/src/app/application/auth.py in spksrc does
// the same thing inside a CGI (execute authenticate.cgi, an empty answer means "not signed in"). WeTTY cannot be a CGI
// (it needs websockets), and DSM's nginx has no auth_request module, so the gate does it in front of WeTTY.

const http = require('node:http');
const net = require('node:net');
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const { spawn, execFile } = require('node:child_process');

// ---- options -----------------------------------------------------------------------------------------------------
const argv = process.argv.slice(2);
const sep = argv.indexOf('--');
const own = sep === -1 ? argv : argv.slice(0, sep);
const childCmd = sep === -1 ? [] : argv.slice(sep + 1);
const opt = {
  listen: '', backend: '', cgi: '/usr/syno/synoman/webman/authenticate.cgi',
  'recheck-ms': '30000', 'ws-recheck-ms': '120000', 'cgi-timeout-ms': '3000', 'max-cgi': '4',
  'idle-ms': String(2 * 3600 * 1000), 'max-session-ms': String(12 * 3600 * 1000),
  'max-sessions': '1000', 'max-sockets': '64', 'max-sockets-per-session': '8', 'neg-ttl-ms': '5000',
  'proof-socket': '', 'proof-max-age-ms': '60000', 'proof-per-minute': '30',
};
for (let i = 0; i < own.length; i += 2) {
  const k = String(own[i]).replace(/^--/, '');
  if (!(k in opt) || own[i + 1] === undefined) { console.error('gate: bad option ' + own[i]); process.exit(2); }
  opt[k] = own[i + 1];
}
if (!opt.listen || !opt.backend || childCmd.length === 0) {
  console.error('usage: gate.js --listen SOCK --backend SOCK [options] -- COMMAND [ARGS...]');
  process.exit(2);
}
const RECHECK_MS = Number(opt['recheck-ms']);
const WS_RECHECK_MS = Number(opt['ws-recheck-ms']);
const CGI_TIMEOUT_MS = Number(opt['cgi-timeout-ms']);
const MAX_CGI = Number(opt['max-cgi']);
const IDLE_MS = Number(opt['idle-ms']);
const MAX_SESSION_MS = Number(opt['max-session-ms']);
const MAX_SESSIONS = Number(opt['max-sessions']);
const MAX_SOCKETS = Number(opt['max-sockets']);
const MAX_SOCKETS_PER_SESSION = Number(opt['max-sockets-per-session']);
const NEG_TTL_MS = Number(opt['neg-ttl-ms']);
const COOKIE = 'wetty_gate';
const PROOF_MAX_AGE_MS = Number(opt['proof-max-age-ms']);
const PROOF_PER_MINUTE = Number(opt['proof-per-minute']);

// ---- logging (throttled so an anonymous flood cannot fill the disk) ----------------------------------------------
const logSeen = new Map();
function log(line) { console.log(new Date().toISOString() + ' ' + line); }
function logThrottled(key, line) {
  const now = Date.now();
  const e = logSeen.get(key);
  if (e && now - e.at < 10000) { e.n++; return; }
  if (e && e.n) { log('(' + e.n + ' similar events suppressed) ' + key); }
  logSeen.set(key, { at: now, n: 0 });
  if (logSeen.size > 2000) { for (const [k, v] of logSeen) { if (now - v.at > 10000) { logSeen.delete(k); } } }
  log(line);
}

// ---- DSM session check -------------------------------------------------------------------------------------------
let inflight = 0;
const negCache = new Map();   // key -> expiry ms; only definite "not signed in" answers are cached

function validUser(u) { return u.length > 0 && u.length <= 64 && !/[\u0000-\u001f\u007f]/.test(u) && u[0] !== '-'; }

// state: ok (user) | denied (DSM says no session) | error (could not ask) | busy (too many checks running)
function runCgi(cookies, token, ip) {
  return new Promise((resolve) => {
    if (inflight >= MAX_CGI) { resolve({ state: 'busy' }); return; }
    inflight++;
    const env = { HTTP_COOKIE: cookies, HTTP_X_SYNO_TOKEN: token, REMOTE_ADDR: ip, REQUEST_METHOD: 'GET' };
    execFile(opt.cgi, [], { env, timeout: CGI_TIMEOUT_MS, maxBuffer: 4096, killSignal: 'SIGKILL' }, (err, stdout) => {
      inflight--;
      // authenticate.cgi answers "no session" with exit status 5 and no output (checked on DSM 7.4); an empty answer with
      // status 0 means the same. Anything else that fails (cannot run, crashes, killed after the timeout) is an error.
      if (err && err.code === 5 && !String(stdout).trim()) { resolve({ state: 'denied' }); return; }
      if (err) { resolve({ state: 'error', why: err.code || err.signal || 'exit' }); return; }
      const user = String(stdout).split('\n')[0].trim();
      if (!user) { resolve({ state: 'denied' }); return; }
      if (!validUser(user)) { resolve({ state: 'error', why: 'bad-user' }); return; }
      resolve({ state: 'ok', user });
    });
  });
}

async function verify(cookies, token, ip) {
  const key = ip + '|' + crypto.createHash('sha256').update(cookies + '\n' + token).digest('hex');
  const now = Date.now();
  const neg = negCache.get(key);
  if (neg && neg > now) { return { state: 'denied' }; }
  const r = await runCgi(cookies, token, ip);
  if (r.state === 'denied') {
    negCache.set(key, now + NEG_TTL_MS);
    if (negCache.size > 2000) { for (const [k, v] of negCache) { if (v <= now) { negCache.delete(k); } } }
  }
  return r;
}

// ---- sessions ----------------------------------------------------------------------------------------------------
const sessions = new Map();   // sid -> { sid, user, ip, token, cookies, created, last, verified, sockets:Set, errors }
let socketCount = 0;

function dropSession(rec, why) {
  sessions.delete(rec.sid);
  for (const s of rec.sockets) { s.destroy(); }
  rec.sockets.clear();
  log('session-end user=' + rec.user + ' ip=' + rec.ip + ' reason=' + why);
}

function getCookie(header, name) {
  for (const part of String(header || '').split(';')) {
    const i = part.indexOf('=');
    if (i > 0 && part.slice(0, i).trim() === name) { return part.slice(i + 1).trim(); }
  }
  return '';
}

function deny(status, reason) { return { ok: false, status, reason }; }

async function authorize(req) {
  const ip = String(req.headers['x-real-ip'] || '');
  if (!net.isIP(ip)) { return deny(400, 'no-client-address'); }
  const cookies = String(req.headers.cookie || '');
  const token = String(req.headers['x-syno-token'] || '');
  let rec = sessions.get(getCookie(cookies, COOKIE));
  const now = Date.now();
  // A cookie presented from another address is refused for this request only: ending the session would let anyone who
  // got hold of the cookie log the real user out.
  if (rec && rec.ip !== ip) { rec = undefined; }
  if (rec && (now - rec.created > MAX_SESSION_MS || now - rec.last > IDLE_MS)) { dropSession(rec, 'expired'); rec = undefined; }
  let newCookie = false;
  if (token || !rec || now - rec.verified > RECHECK_MS) {
    const useToken = token || (rec && rec.token) || '';
    // cheap pre-check: without a DSM session cookie and token there is nothing to ask DSM, so no process is started
    if (!/(^|;\s*)id=/.test(cookies) || !useToken) { return deny(403, 'no-session'); }
    const r = await verify(cookies, useToken, ip);
    if (r.state === 'denied') {
      if (rec) { dropSession(rec, 'dsm-session-ended'); }
      return deny(403, 'not-signed-in');
    }
    if (r.state !== 'ok') { return deny(503, 'cannot-verify:' + (r.why || r.state)); }
    if (rec && rec.user !== r.user) { dropSession(rec, 'user-changed'); rec = undefined; }
    if (!rec) {
      for (const s of sessions.values()) { if (s.user === r.user && s.ip === ip) { rec = s; break; } }
      if (!rec) {
        if (sessions.size >= MAX_SESSIONS) { return deny(503, 'too-many-sessions'); }
        rec = { sid: crypto.randomBytes(32).toString('base64url'), user: r.user, ip, created: now, sockets: new Set(), errors: 0 };
        sessions.set(rec.sid, rec);
        log('session-start user=' + rec.user + ' ip=' + rec.ip);
      }
      newCookie = true;
    }
    rec.token = useToken;
    rec.cookies = cookies;
    rec.verified = now;
    rec.errors = 0;
  }
  rec.last = now;
  return { ok: true, rec, newCookie };
}

function setCookieHeader(req, rec) {
  const secure = String(req.headers['x-forwarded-proto'] || '') === 'https' ? '; Secure' : '';
  return COOKIE + '=' + rec.sid + '; Path=/wetty; HttpOnly; SameSite=Strict' + secure;
}

// ---- proxying ----------------------------------------------------------------------------------------------------
const STRIP = new Set(['cookie', 'x-syno-token', 'remote-user']);

function backendHeaders(req, rec) {
  const h = {};
  for (const [k, v] of Object.entries(req.headers)) { if (!STRIP.has(k)) { h[k] = v; } }
  h['remote-user'] = rec.user;   // verified by DSM; any client-sent value was dropped above
  return h;
}

const DENY_TEXT = {
  403: 'You are not signed in to DSM. Open WeTTY from the DSM main menu.',
  503: 'WeTTY cannot verify your DSM session right now. Try again in a moment.',
  400: 'Bad request.',
};

function sendDeny(res, d) {
  const body = '<!doctype html><meta charset="utf-8"><title>WeTTY</title><p>' + (DENY_TEXT[d.status] || 'Denied.') + '</p>';
  res.writeHead(d.status, { 'Content-Type': 'text/html; charset=utf-8', 'Cache-Control': 'no-store', 'Content-Length': Buffer.byteLength(body) });
  res.end(body);
}

const server = http.createServer(async (req, res) => {
  req.pause();
  let a;
  try { a = await authorize(req); } catch (e) { a = deny(503, 'internal-error'); }
  if (!a.ok) {
    logThrottled('deny ip=' + req.headers['x-real-ip'] + ' ' + a.reason, 'deny ip=' + req.headers['x-real-ip'] + ' status=' + a.status + ' reason=' + a.reason);
    req.resume();
    sendDeny(res, a);
    return;
  }
  const up = http.request({ socketPath: opt.backend, method: req.method, path: req.url, headers: backendHeaders(req, a.rec) }, (ur) => {
    if (a.newCookie) { res.setHeader('Set-Cookie', setCookieHeader(req, a.rec)); }
    res.writeHead(ur.statusCode, ur.headers);
    ur.pipe(res);
  });
  up.on('error', () => {
    if (!res.headersSent) { res.writeHead(502, { 'Content-Type': 'text/plain' }); }
    res.end('WeTTY is not answering');
  });
  res.on('close', () => up.destroy());
  req.pipe(up);
  req.resume();
});

server.on('upgrade', async (req, sock, head) => {
  sock.on('error', () => {});
  let a;
  try { a = await authorize(req); } catch (e) { a = deny(503, 'internal-error'); }
  const refuse = (status, reason) => {
    logThrottled('deny-ws ip=' + req.headers['x-real-ip'] + ' ' + reason, 'deny-ws ip=' + req.headers['x-real-ip'] + ' status=' + status + ' reason=' + reason);
    sock.end('HTTP/1.1 ' + status + ' Denied\r\nConnection: close\r\nContent-Length: 0\r\n\r\n');
  };
  if (!a.ok) { refuse(a.status, a.reason); return; }
  const rec = a.rec;
  if (socketCount >= MAX_SOCKETS || rec.sockets.size >= MAX_SOCKETS_PER_SESSION) { refuse(503, 'too-many-connections'); return; }
  log('ws-open user=' + rec.user + ' ip=' + rec.ip);
  const upstream = net.connect(opt.backend);
  socketCount++;
  rec.sockets.add(sock);
  let done = false;
  const finish = () => {
    if (done) { return; }
    done = true;
    socketCount--;
    rec.sockets.delete(sock);
    sock.destroy();
    upstream.destroy();
    log('ws-close user=' + rec.user + ' ip=' + rec.ip);
  };
  sock.on('close', finish);
  upstream.on('close', finish);
  upstream.on('error', finish);
  upstream.on('connect', () => {
    let out = req.method + ' ' + req.url + ' HTTP/' + req.httpVersion + '\r\n';
    for (let i = 0; i < req.rawHeaders.length; i += 2) {
      if (!STRIP.has(req.rawHeaders[i].toLowerCase())) { out += req.rawHeaders[i] + ': ' + req.rawHeaders[i + 1] + '\r\n'; }
    }
    out += 'Remote-User: ' + rec.user + '\r\n\r\n';
    upstream.write(out);
    if (head && head.length) { upstream.write(head); }
    sock.pipe(upstream);
    upstream.pipe(sock);
  });
});

// ---- housekeeping ------------------------------------------------------------------------------------------------
// Re-check sessions that have open websockets, so a DSM logout ends the terminal. A definite "not signed in" ends it at
// once; failures to ask (timeout, crash) only after three in a row, so one hiccup does not kill a working terminal.
setInterval(async () => {
  for (const rec of [...sessions.values()]) {
    if (rec.sockets.size === 0 || !sessions.has(rec.sid)) { continue; }
    const r = await runCgi(rec.cookies, rec.token, rec.ip);
    if (!sessions.has(rec.sid)) { continue; }
    if (r.state === 'ok' && r.user === rec.user) { rec.errors = 0; rec.verified = Date.now(); }
    else if (r.state === 'denied' || r.state === 'ok') { dropSession(rec, 'dsm-session-ended'); }
    else if (++rec.errors >= 3) { dropSession(rec, 'cannot-verify'); }
  }
}, WS_RECHECK_MS).unref();

setInterval(() => {
  const now = Date.now();
  for (const rec of [...sessions.values()]) {
    if (now - rec.created > MAX_SESSION_MS) { dropSession(rec, 'expired'); }
    else if (rec.sockets.size === 0 && now - rec.last > IDLE_MS) { dropSession(rec, 'idle'); }
  }
}, 60000).unref();

// ---- session proof for a helper (optional) -----------------------------------------------------------------------
// With --proof-socket, a helper that runs as the package user (the sshpass stand-in that WeTTY starts) can ask for
// the proof of a user's DSM session: "DSM1|<Cookie header>|<X-SYNO-TOKEN>|<client IP>". DSM's sshd (or the OpenSSH
// package's) accepts that as the login through the WeTTY Extensions package's PAM module, which runs authenticate.cgi with it, so the user is
// not asked for a password again.
// The gate hands it out only for the user the helper names, and only for a session that DSM verified a moment ago and
// that has a terminal window open now. The socket is in the private directory, so nobody else can reach it.
let proofWindowStart = 0, proofWindowCount = 0;
function proofRecord(user) {
  let best;
  const now = Date.now();
  for (const rec of sessions.values()) {
    if (rec.user !== user || rec.sockets.size === 0 || !rec.cookies || !rec.token) { continue; }
    if (now - rec.verified > PROOF_MAX_AGE_MS) { continue; }
    if (!best || rec.last > best.last) { best = rec; }
  }
  return best || null;
}
function proofString(best) {
  // the gate's own cookie is not part of the DSM session
  const cookies = best.cookies.split(';').map((c) => c.trim()).filter((c) => c && !c.startsWith(COOKIE + '=')).join('; ');
  return 'DSM1|' + cookies + '|' + best.token + '|' + best.ip;
}

function startProofServer() {
  const ps = net.createServer((c) => {
    c.setTimeout(2000, () => c.destroy());
    c.on('error', () => {});
    let buf = '';
    c.on('data', (d) => {
      buf += d.toString('utf8');
      if (buf.length > 300) { c.destroy(); return; }
      const nl = buf.indexOf('\n');
      if (nl === -1) { return; }
      const user = buf.slice(0, nl).trim();
      buf = '';
      const now = Date.now();
      if (now - proofWindowStart > 60000) { proofWindowStart = now; proofWindowCount = 0; }
      const reply = (answer, why) => {
        log((answer ? 'proof-grant user=' : 'proof-deny user=') + user.replace(/[^\w.@-]/g, '?') + (why ? ' reason=' + why : ''));
        c.end(answer + '\n');
      };
      if (++proofWindowCount > PROOF_PER_MINUTE) { logThrottled('proof-limit', 'proof-limit: too many requests'); reply('', 'rate-limit'); return; }
      const rec = validUser(user) ? proofRecord(user) : null;
      if (!rec) { reply('', 'no-open-terminal'); return; }
      // ask DSM right now: a session that was signed out a moment ago must not get a proof
      verify(rec.cookies, rec.token, rec.ip).then((r) => {
        if (r.state === 'ok' && r.user === user) { rec.verified = Date.now(); reply(proofString(rec)); }
        else if (r.state === 'denied') { dropSession(rec, 'signed-out'); reply('', 'signed-out'); }
        else { reply('', 'dsm-check-failed'); }
      }).catch(() => reply('', 'dsm-check-failed'));
    });
  });
  try { fs.unlinkSync(opt['proof-socket']); } catch (e) { /* not there */ }
  ps.listen(opt['proof-socket'], () => { fs.chmodSync(opt['proof-socket'], 0o600); });
}

// ---- startup -----------------------------------------------------------------------------------------------------
try { fs.accessSync(opt.cgi, fs.constants.X_OK); } catch (e) {
  log('WARNING: ' + opt.cgi + ' is missing or not executable; every connection will be refused (503)');
}
fs.mkdirSync(path.dirname(opt.backend), { recursive: true, mode: 0o700 });
fs.chmodSync(path.dirname(opt.backend), 0o700);
for (const s of [opt.listen, opt.backend]) { try { fs.unlinkSync(s); } catch (e) { /* not there */ } }

const child = spawn(childCmd[0], childCmd.slice(1), { stdio: ['ignore', 'inherit', 'inherit'] });
child.on('error', (e) => { log('cannot start WeTTY: ' + e.message); process.exit(1); });
child.on('exit', (code, sig) => { log('WeTTY exited (' + (sig || code) + '); stopping'); process.exit(1); });

server.listen(opt.listen, () => { log('gate listening on ' + opt.listen + ', WeTTY on ' + opt.backend); });
if (opt['proof-socket']) { startProofServer(); }
function shutdown() { try { child.kill('SIGTERM'); } catch (e) { /* gone */ } server.close(); setTimeout(() => process.exit(0), 500).unref(); }
process.on('SIGTERM', shutdown);
process.on('SIGINT', shutdown);
