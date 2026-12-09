{
  // spksrc:scheduled-task -- activate_v2 of the step (install and upgrade wizards):
  // when every task is already in place, the same text, owner and enabled, there is
  // nothing to do: the step remembers it (tasksCurrent), greys the password field out, and
  // Next goes on past the manual setup page. Back on this step without the tasks created,
  // it takes a new try.
  var step = arguments[0], wizard = arguments[1];
  try {
    var owner = step.owner || wizard;
    if (!step.tasksCreated) { step.taskDone = false; }
    step.tasksCurrent = false;
    var tasks = @TASKS@;
    // DSM answers the owner as {"0": "root"}, or maybe as a plain name: read both.
    var ownerOf = function (o) { if (o && typeof o === 'object') { for (var k in o) { return o[k]; } return ''; } return o; };
    var current = 0;
    var check = function (t) {
      var call = { api: 'SYNO.Core.EventScheduler', method: 'get', version: 1,
        params: { task_name: t.name }, scope: step,
        callback: function (ok, found) {
          if (!ok || !found || found.task_name !== t.name || found.operation !== t.operation) { return; }
          if (found.enable === false) { return; }
          if (found.owner !== undefined && ownerOf(found.owner) !== t.owner) { return; }
          current++;
          if (current !== tasks.length) { return; }
          step.tasksCurrent = true;
          var pwField = step.getForm().findField('scheduled_task_password');
          if (pwField && pwField.setDisabled) { pwField.setDisabled(true); }
        } };
      if (owner.sendWebAPI) { owner.sendWebAPI(call); }
      else if (window.SYNO && SYNO.API && SYNO.API.Request) { SYNO.API.Request(call); }
    };
    for (var i = 0; i < tasks.length; i++) { check(tasks[i]); }
  } catch (ignore) {}
}
