{
  // spksrc:scheduled-task -- activate_v2 of the step (install and upgrade wizards):
  // when every task is already in place with this very text, the box starts unticked.
  // Back on this step without the tasks created, it takes a new try.
  var step = arguments[0], wizard = arguments[1];
  try {
    var owner = step.owner || wizard;
    if (!(owner.spksrcScheduledTasks || {}).created) { step.taskDone = false; }
    var tasks = @TASKS@;
    var current = 0;
    var check = function (t) {
      var call = { api: 'SYNO.Core.EventScheduler', method: 'get', version: 1,
        params: { task_name: t.name }, scope: step,
        callback: function (ok, found) {
          if (!ok || !found || found.task_name !== t.name || found.operation !== t.operation) { return; }
          current++;
          if (current !== tasks.length) { return; }
          var box = step.getForm().findField('scheduled_task_create');
          if (box) { box.setValue(false); }
        } };
      if (owner.sendWebAPI) { owner.sendWebAPI(call); }
      else if (window.SYNO && SYNO.API && SYNO.API.Request) { SYNO.API.Request(call); }
    };
    for (var i = 0; i < tasks.length; i++) { check(tasks[i]); }
  } catch (ignore) {}
}
