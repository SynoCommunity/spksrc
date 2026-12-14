// Shown by the DSM window when the page of the package cannot be opened. 404 comes from DSM's own web server (the
// package's route is missing or blocked); 403 and 503 come from WeTTY's session check (not signed in to DSM / cannot
// verify the session); anything else means the service itself is not answering.
(function () {
    var q = new URLSearchParams(location.search), code = Number(q.get("code")) || 0;
    var user = "";
    try { user = decodeURIComponent((location.hash.match(/[#&]u=([^&]*)/) || [])[1] || ""); } catch (e) { /* malformed escape: no user name */ }
    var target = "/wetty/ssh/" + encodeURIComponent(user);
    document.body.setAttribute("data-kind", code === 404 ? "route" : code === 403 ? "session" : code === 503 ? "verify" : "down");
    document.getElementById("code").textContent = code ? "DSM answered HTTP " + code + "." : "DSM did not answer.";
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
        // the session check needs the DSM token, which the DSM desktop (the parent window) knows
        var token = "";
        try { token = (window.parent !== window && window.parent._S && window.parent._S("SynoToken")) || ""; } catch (e) { /* not inside DSM */ }
        fetch(target, {credentials: "same-origin", cache: "no-store", headers: {"X-SYNO-TOKEN": token}}).then(function (r) {
            if (r.status >= 400) { throw new Error("not yet"); }
            location.replace(target);
        }).catch(function () { again.textContent = "Still not reachable."; });
    };
})();
