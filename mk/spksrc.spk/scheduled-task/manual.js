{
  // spksrc:scheduled-task -- activate_v2 of the manual setup page, which follows the
  // step that creates the tasks (create.js). Once they are created, the page is skipped:
  // forward when coming from that step, back when coming back to it.
  var step = arguments[0], wizard = arguments[1];
  try {
    var owner = step.owner || wizard;
    var state = owner.spksrcScheduledTasks || {};
    if (!state.created) { return; }
    var forward = state.forward;
    state.forward = false;
    var target = owner.goNext ? owner : (wizard && wizard.goNext ? wizard : null);
    if (target) { setTimeout(function () { try { if (forward) { target.goNext(); } else { target.goBack(); } } catch (ignore) {} }, 0); }
  } catch (ignore) {}
}
