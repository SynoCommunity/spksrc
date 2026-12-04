// File Light: a DSM window around one static page. The page reads sizes through File Station's WebAPI with the
// browser's own session, so there is nothing to start, stop or authorise here.
Ext.define("SYNO.SDS.FileLight.Application", {
    extend: "SYNO.SDS.AppInstance",
    appWindowName: "SYNO.SDS.FileLight.MainWindow"
});

Ext.define("SYNO.SDS.FileLight.MainWindow", {
    extend: "SYNO.SDS.AppWindow",

    constructor: function (cfg) {
        this.appInstance = cfg.appInstance;   // DSM reads icon/app info from it during construction

        // DSM's sync token travels in the URL fragment: never sent to a server, removed from the address by the page.
        var token = _S("SynoToken") || "";
        this.callParent([Ext.apply({
            width: 820, height: 560, minWidth: 460, minHeight: 320,
            layout: "fit",
            items: [{
                xtype: "box",
                autoEl: {
                    tag: "iframe", frameborder: "0", style: "width:100%;height:100%;border:0",
                    src: "/webman/3rdparty/file-light/web/index.html#t=" + encodeURIComponent(token)
                }
            }]
        }, cfg)]);
    }
});
