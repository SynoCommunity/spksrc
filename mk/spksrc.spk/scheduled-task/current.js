{
  // spksrc:scheduled-task -- activate_v2 of the step (install and upgrade wizards). The
  // tasks are always created or updated, even when already current. Back on this step
  // without them created, it takes a new try.
  var step = arguments[0], wizard = arguments[1];
  try {
    if (!step.tasksCreated) { step.taskDone = false; }
  } catch (ignore) {}
}
