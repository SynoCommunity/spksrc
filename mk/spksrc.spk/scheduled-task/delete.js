{
  // spksrc:scheduled-task -- deactivate_v2 of the step (uninstall wizard): runs the
  // shutdown task, if any, then deletes every task.
  var step = arguments[0], wizard = arguments[1], action = arguments[2];
  if (action !== 'next' || step.taskDone) { return true; }
  step.taskDone = true;
  try {
    var owner = step.owner || wizard;
    var tasks = @TASKS@;
    var send = function (method, name, cb) {
      var call = { api: 'SYNO.Core.EventScheduler', method: method, version: 1,
        params: { task_name: name }, scope: step, callback: cb || function () {} };
      if (owner.sendWebAPI) { owner.sendWebAPI(call); }
      else if (window.SYNO && SYNO.API && SYNO.API.Request) { SYNO.API.Request(call); }
    };
    var removeAll = function () { for (var i = 0; i < tasks.length; i++) { send('delete', tasks[i].name); } };
    var stop = null;
    for (var i = 0; i < tasks.length; i++) { if (tasks[i].event === 'shutdown') { stop = tasks[i]; } }
    if (stop) { send('run', stop.name, removeAll); } else { removeAll(); }
  } catch (ignore) {}
  return true;
}
