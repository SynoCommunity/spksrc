// Shown by the DSM window when the page of the package cannot be reached. 404 comes from DSM's own web server (the
// package's route is missing or blocked); anything else means the service itself is not answering.
(function () {
    var code = Number(new URLSearchParams(location.search).get("code")) || 0;
    document.body.setAttribute("data-kind", code === 404 ? "route" : "down");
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
        fetch("/custom-shortcuts/api/me", {credentials: "same-origin", cache: "no-store"}).then(function (r) {
            if (r.status === 404 || r.status >= 500) { throw new Error("not yet"); }
            location.replace("/custom-shortcuts/" + location.hash);   // the token in the fragment goes along
        }).catch(function () { again.textContent = "Still not reachable."; });
    };
})();
