{
  // spksrc:scheduled-task -- activate_v2 of the step (install and upgrade wizards):
  // when the task is already in place with this very text, the box starts unticked.
  var step = arguments[0], wizard = arguments[1];
  try {
    var owner = step.owner || wizard;
    var text = @OPERATION@;
    var call = { api: 'SYNO.Core.EventScheduler', method: 'get', version: 1,
      params: { task_name: @TASK_NAME@ }, scope: step,
      callback: function (ok, found) {
        if (!ok || !found || found.task_name !== @TASK_NAME@ || found.operation !== text) { return; }
        var box = step.getForm().findField('scheduled_task_create');
        if (box) { box.setValue(false); }
      } };
    if (owner.sendWebAPI) { owner.sendWebAPI(call); }
    else if (window.SYNO && SYNO.API && SYNO.API.Request) { SYNO.API.Request(call); }
  } catch (ignore) {}
}
