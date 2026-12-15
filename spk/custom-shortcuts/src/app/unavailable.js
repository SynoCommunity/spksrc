// Shown by the DSM window when the page of the package cannot be reached. 404 comes from DSM's own web server (the
// package's route is missing or blocked); anything else means the service itself is not answering.
(function () {
    var code = Number(new URLSearchParams(location.search).get("code")) || 0;
    // the desktop passes its language (l=fre) after the #; English is the fallback for a missing language or text
    var lang = new URLSearchParams(location.hash.slice(1)).get("l") || "enu";
    var ALL = window.UNAVAILABLE_TEXT || {};
    function say(key, params) {
        var text = (ALL[lang] && ALL[lang][key]) || (ALL.enu && ALL.enu[key]) || key;
        return text.replace(/\{(\w+)\}/g, function (m, k) { return params && params[k] !== undefined ? params[k] : m; });
    }
    // **bold** becomes <b>, as the English page has it
    function fill(el, text) {
        el.textContent = "";
        text.split("**").forEach(function (part, i) {
            if (!part) { return; }
            if (i % 2) { var b = document.createElement("b"); b.textContent = part; el.appendChild(b); } else { el.appendChild(document.createTextNode(part)); }
        });
    }
    Array.prototype.forEach.call(document.querySelectorAll("[data-u]"), function (el) { fill(el, say(el.getAttribute("data-u"))); });
    if (/^[a-z]{3}$/.test(lang) && ALL[lang]) { document.documentElement.lang = {chs: "zh-Hans", fre: "fr", ger: "de", ita: "it", jpn: "ja", ptb: "pt-BR", rus: "ru", spn: "es"}[lang] || "en"; }
    document.body.setAttribute("data-kind", code === 404 ? "route" : "down");
    document.getElementById("code").textContent = code ? say("u.http", {code: code}) : say("u.none");
    // inside the DSM window the page can open DSM's own settings page for the user (same origin as the desktop)
    var launch = null;
    try { if (window.parent !== window && window.parent.SYNO && window.parent.SYNO.SDS.AppLaunch) { launch = window.parent.SYNO.SDS.AppLaunch; } } catch (e) { /* not inside DSM */ }
    if (launch) {
        var open = document.getElementById("openCp");
        open.hidden = false;
        open.onclick = function () { launch("SYNO.SDS.AdminCenter.Application", {fn: "SYNO.SDS.AdminCenter.Login.Main", tab: "applications"}); };
    }
    document.getElementById("retry").onclick = function () {
        var again = document.getElementById("again");
        again.textContent = "";
        fetch("/custom-shortcuts/api/me", {credentials: "same-origin", cache: "no-store"}).then(function (r) {
            if (r.status === 404 || r.status >= 500) { throw new Error("not yet"); }
            location.replace("/custom-shortcuts/" + location.hash);   // the token in the fragment goes along
        }).catch(function () { again.textContent = say("u.still"); });
    };
})();
