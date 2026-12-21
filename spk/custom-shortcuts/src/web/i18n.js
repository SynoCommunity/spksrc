// Translations for the management window. The window takes the language of the signed-in DSM user: the DSM desktop passes
// its language code (enu, fre, ger, ...) in the address; anything that is not translated here shows in English.
// One file per language in lang/, English (lang/enu.js) is the source of truth.
(function (root) {
  'use strict';
  var tables = {}, lang = 'enu', plural = null;
  var BCP47 = { enu: 'en', chs: 'zh-Hans', fre: 'fr', ger: 'de', ita: 'it', jpn: 'ja', ptb: 'pt-BR', rus: 'ru', spn: 'es' };

  function add(code, table) { tables[code] = table; }
  function use(code) {
    lang = tables[code] ? code : 'enu';
    try { plural = new Intl.PluralRules(BCP47[lang] || 'en'); } catch (e) { plural = null; }
    if (root.document) root.document.documentElement.lang = BCP47[lang] || 'en';
    return lang;
  }
  function fill(text, params) {
    return text.replace(/\{(\w+)\}/g, function (m, k) { return params && params[k] !== undefined ? String(params[k]) : m; });
  }
  // the key in the chosen language, else in English
  function raw(key) {
    var own = tables[lang];
    if (own && Object.prototype.hasOwnProperty.call(own, key)) return own[key];
    return tables.enu ? tables.enu[key] : undefined;
  }
  function t(key, params) { var s = raw(key); return s === undefined ? key : fill(s, params); }
  // plural forms: key.one, key.other (and .few, .many); the number goes in as {n}
  function tn(key, n, params) {
    var cat = plural ? plural.select(n) : (n === 1 ? 'one' : 'other');
    var own = tables[lang] || {}, s = own[key + '.' + cat];
    if (s === undefined) s = own[key + '.other'];
    if (s === undefined) s = raw(key + '.' + cat);
    if (s === undefined) s = raw(key + '.other');
    return s === undefined ? key : fill(s, Object.assign({ n: n }, params));
  }
  // the page marks what to translate: data-i (text), data-i-title, data-i-aria, data-i-ph, data-i-tip (tooltip + label)
  function apply(el) {
    var q = function (a) { return [].slice.call((el || root.document).querySelectorAll('[' + a + ']')); };
    q('data-i').forEach(function (n) { n.textContent = t(n.getAttribute('data-i')); });
    q('data-i-title').forEach(function (n) { n.setAttribute('title', t(n.getAttribute('data-i-title'))); });
    q('data-i-aria').forEach(function (n) { n.setAttribute('aria-label', t(n.getAttribute('data-i-aria'))); });
    q('data-i-ph').forEach(function (n) { n.setAttribute('placeholder', t(n.getAttribute('data-i-ph'))); });
    q('data-i-tip').forEach(function (n) { var s = t(n.getAttribute('data-i-tip')); n.setAttribute('data-tip', s); n.setAttribute('aria-label', s); });
  }
  var api = { add: add, use: use, t: t, tn: tn, apply: apply, tables: tables, codes: BCP47 };
  if (typeof module === 'object' && module.exports) module.exports = api; else root.I18N = api;
})(typeof window !== 'undefined' ? window : this);
