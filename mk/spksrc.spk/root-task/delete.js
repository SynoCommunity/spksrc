{
  // spksrc:root-scheduled-task -- deactivate_v2 of the step (uninstall wizard): deletes the task.
  var step = arguments[0], wizard = arguments[1], action = arguments[2];
  if (action !== 'next' || step.rootTaskDone) { return true; }
  step.rootTaskDone = true;
  try {
    var owner = step.owner || wizard;
    var call = { api: 'SYNO.Core.EventScheduler', method: 'delete', version: 1,
      params: { task_name: @TASK_NAME@ }, scope: step, callback: function () {} };
    if (owner.sendWebAPI) { owner.sendWebAPI(call); }
    else if (window.SYNO && SYNO.API && SYNO.API.Request) { SYNO.API.Request(call); }
  } catch (ignore) {}
  return true;
}
