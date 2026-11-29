// Input rules for a shortcut. One file, two users: the browser runs it for live feedback, and the server requires it
// again and enforces the very same rules, so what the form accepts is exactly what the backend will store.
// Each check returns an error message, or '' when the value is fine.
(function (root, factory) {
  if (typeof module === 'object' && module.exports) module.exports = factory(); else root.Rules = factory();
})(this, function () {
  var LIMITS = { title: 60, comment: 200, url: 2000 };
  // Control characters (including newlines and tabs), line separators, and invisible or direction-changing
  // characters ("Trojan source" style tricks) have no place in a menu label or an address.
  var HIDDEN = /[\u0000-\u001f\u007f-\u009f\u00ad\u061c\u180e\u200b-\u200f\u2028-\u202e\u2060-\u206f\ufeff\ufff9-\ufffb]/;
  var MARKUP = /[<>]/;
  var URL_BAD = /[\s"<>\\`^{|}]/;   // raw characters that are never valid in an address (percent-encode them if needed)

  function plain(label, value, max, required) {
    var v = typeof value === 'string' ? value.trim() : '';
    if (typeof value !== 'string' && value !== undefined && value !== null) return label + ' must be text';
    if (!v) return required ? label + ' is required' : '';
    if (v.length > max) return label + ' is too long (' + v.length + ' of ' + max + ' characters)';
    if (HIDDEN.test(v)) return label + ' cannot contain control, line-break or invisible characters';
    if (MARKUP.test(v)) return label + ' cannot contain < or >';
    return '';
  }
  function title(v) { return plain('Title', v, LIMITS.title, true); }
  function comment(v) { return plain('Comment', v, LIMITS.comment, false); }
  function url(value) {
    var v = typeof value === 'string' ? value.trim() : '';
    if (!v) return 'Address is required';
    if (v.length > LIMITS.url) return 'Address is too long';
    if (!/^https?:\/\//i.test(v)) return 'Address must start with http:// or https://';
    if (HIDDEN.test(v) || URL_BAD.test(v)) return 'Address contains a character that is not allowed (spaces, quotes, < > \\ ` ^ { | } or hidden characters). Percent-encode it if it is really part of the address';
    if (/^https?:\/\/[\/?#]/i.test(v)) return 'Address needs a host name right after http:// or https://';
    var u;
    try { u = new URL(v); } catch (e) { return 'That is not a valid web address'; }
    if (!u.hostname) return 'Address needs a host name';
    if (u.username || u.password) return 'Do not put a user name or password in the address: it would be visible to everyone who can see the shortcut';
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
    if (Array.from(v).length !== 1) return 'Use a single character';
    if (HIDDEN.test(v) || MARKUP.test(v)) return 'Use a visible letter, digit or symbol';
    return '';
  }
  return { LIMITS: LIMITS, HIDDEN: HIDDEN, title: title, comment: comment, url: url, urlKey: urlKey, letter: letter };
});
