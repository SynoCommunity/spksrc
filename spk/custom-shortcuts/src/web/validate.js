// Input rules for a shortcut. One file, two users: the browser runs it for live feedback, and the server requires it
// again and enforces the very same rules, so what the form accepts is exactly what the backend will store.
// Each check returns an error message, or '' when the value is fine.
(function (root, factory) {
  if (typeof module === 'object' && module.exports) module.exports = factory(); else root.Rules = factory();
})(this, function () {
  var LIMITS = { title: 60, comment: 200, url: 2000 };
  // The server uses these English texts. The browser plugs in its translator (Rules.translate) and gets the same keys in
  // the language of the window; a key it does not know falls back to this table.
  var EN = {
    'v.title': 'Title', 'v.comment': 'Comment',
    'v.required': '{label} is required', 'v.long': '{label} is too long ({n} of {max} characters)',
    'v.hidden': '{label} cannot contain control, line-break or invisible characters', 'v.markup': '{label} cannot contain < or >',
    'v.text': '{label} must be text',
    'v.url.required': 'Address is required', 'v.url.long': 'Address is too long', 'v.url.scheme': 'Address must start with http:// or https://',
    'v.url.chars': 'Address contains a character that is not allowed (spaces, quotes, < > \\ ` ^ { | } or hidden characters). Percent-encode it if it is really part of the address.',
    'v.url.after': 'Address needs a host name right after http:// or https://', 'v.url.invalid': 'That is not a valid web address',
    'v.url.host': 'Address needs a host name',
    'v.url.cred': 'Do not put a user name or password in the address: it would be visible to everyone who can see the shortcut',
    'v.letter.single': 'Use a single character', 'v.letter.visible': 'Use a visible letter, digit or symbol'
  };
  var tr = null;
  function say(key, params) {
    if (tr) { var s = tr(key, params); if (s !== key) return s; }
    return EN[key].replace(/\{(\w+)\}/g, function (m, k) { return params && params[k] !== undefined ? String(params[k]) : m; });
  }
  // Control characters (including newlines and tabs), line separators, and invisible or direction-changing
  // characters ("Trojan source" style tricks) have no place in a menu label or an address.
  var HIDDEN = /[\u0000-\u001f\u007f-\u009f\u00ad\u061c\u180e\u200b-\u200f\u2028-\u202e\u2060-\u206f\ufeff\ufff9-\ufffb]/;
  var MARKUP = /[<>]/;
  var URL_BAD = /[\s"<>\\`^{|}]/;   // raw characters that are never valid in an address (percent-encode them if needed)

  function plain(label, value, max, required) {   // label: 'v.title' or 'v.comment'
    var v = typeof value === 'string' ? value.trim() : '';
    var name = say(label);
    if (typeof value !== 'string' && value !== undefined && value !== null) return say('v.text', { label: name });
    if (!v) return required ? say('v.required', { label: name }) : '';
    if (v.length > max) return say('v.long', { label: name, n: v.length, max: max });
    if (HIDDEN.test(v)) return say('v.hidden', { label: name });
    if (MARKUP.test(v)) return say('v.markup', { label: name });
    return '';
  }
  function title(v) { return plain('v.title', v, LIMITS.title, true); }
  function comment(v) { return plain('v.comment', v, LIMITS.comment, false); }
  function url(value) {
    var v = typeof value === 'string' ? value.trim() : '';
    if (!v) return say('v.url.required');
    if (v.length > LIMITS.url) return say('v.url.long');
    if (!/^https?:\/\//i.test(v)) return say('v.url.scheme');
    if (HIDDEN.test(v) || URL_BAD.test(v)) return say('v.url.chars');
    if (/^https?:\/\/[\/?#]/i.test(v)) return say('v.url.after');
    var u;
    try { u = new URL(v); } catch (e) { return say('v.url.invalid'); }
    if (!u.hostname) return say('v.url.host');
    if (u.username || u.password) return say('v.url.cred');
    return '';
  }
  // Two addresses that open the same page compare equal: host case, a default port, a trailing slash and the #fragment
  // are ignored. Used to spot duplicates and to match entries when importing.
  function urlKey(value) {
    try {
      var u = new URL(String(value).trim());
      var path = u.pathname.replace(/\/+$/, '');
      return u.protocol + '//' + u.hostname.toLowerCase() + (u.port ? ':' + u.port : '') + path + u.search;
    } catch (e) { return String(value).trim().toLowerCase(); }
  }
  // The character on a letter tile: empty (use the title's first letter) or exactly one visible character.
  function letter(value) {
    var v = typeof value === 'string' ? value.trim() : '';
    if (!v) return '';
    if (Array.from(v).length !== 1) return say('v.letter.single');
    if (HIDDEN.test(v) || MARKUP.test(v)) return say('v.letter.visible');
    return '';
  }
  return { LIMITS: LIMITS, HIDDEN: HIDDEN, MESSAGES: EN, translate: function (fn) { tr = fn; }, title: title, comment: comment, url: url, urlKey: urlKey, letter: letter };
});
