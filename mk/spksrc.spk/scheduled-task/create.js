{
  // spksrc:scheduled-task -- deactivate_v2 of the step (install and upgrade wizards).
  // The task, whether it runs as root, and the step title come from steps.jq.
  var step = arguments[0], wizard = arguments[1], action = arguments[2];
  var owner = step.owner || wizard;
  var title = "@TITLE@";
  var asRoot = @AS_ROOT@;
  var show = function (text) {
    try { if (owner.getMsgBox) { owner.getMsgBox().alert(title, text); return; } } catch (ignore) {}
    window.alert(text);
  };
  var idle = function () { try { if (owner.clearStatusBusy) { owner.clearStatusBusy(); } } catch (ignore) {} };
  var manual = "DSM did not create the task. Untick the box and follow the manual steps below.";
  try {
    if (action !== 'next' || step.taskDone) { return true; }
    var form = step.getForm();
    var box = form.findField('scheduled_task_create');
    var pwField = form.findField('scheduled_task_password');
    // The password never leaves this step: the field is emptied before the wizard
    // goes on, so it is not handed to the package scripts with the other answers.
    if (!box || !box.getValue()) { if (pwField) { pwField.setValue(''); } step.taskDone = true; return true; }
    var pw = '';
    if (asRoot) {
      pw = pwField ? pwField.getValue() : '';
      if (!pw) { show("Enter your password, or untick the box to set the task up by hand."); return false; }
      pwField.setValue('');
    }
    var request = function (api, method, version, params, cb) {
      var call = { api: api, method: method, version: version, params: params, scope: step,
        callback: function (success, response) {
          try { cb(success, response); } catch (e) { idle(); show(manual + ' (' + e + ')'); }
        } };
      if (owner.sendWebAPI) { owner.sendWebAPI(call); }
      else if (step.sendWebAPI) { step.sendWebAPI(call); }
      else if (window.SYNO && SYNO.API && SYNO.API.Request) { SYNO.API.Request(call); }
      else { throw new Error('no DSM WebAPI client in this window'); }
    };
    // DSM's WebAPI clients hand errors over either as { code } or as { error: { code } }.
    var errOf = function (r) { if (!r) { return null; } if (r.code) { return r; } return r.error && r.error.code ? r.error : null; };
    var codeOf = function (r) { var e = errOf(r); return e ? e.code : 0; };
    var fail = function (text, r) {
      idle();
      var e = errOf(r);
      show(text + (e ? ' [' + e.code + (e.errors ? ' ' + JSON.stringify(e.errors) : '') + ']' : ''));
    };
    var task = @TASK@;
    try { if (owner.setStatusBusy) { owner.setStatusBusy(); } } catch (ignore) {}
    var save = function (ok, res) {
      pw = '';
      if (!ok) { fail("DSM did not accept the password.", res); return; }
      if (res && res.SynoConfirmPWToken) { task.SynoConfirmPWToken = res.SynoConfirmPWToken; }
      // get answers success with no data for a task that does not exist: "exists"
      // means get returned it, and the result is checked with list at the end.
      request('SYNO.Core.EventScheduler', 'get', 1, { task_name: task.task_name }, function (okGet, found) {
        var exists = !!(okGet && found && found.task_name === task.task_name);
        if (exists) { task.old_task_name = task.task_name; }
        var method = exists ? 'set' : 'create';
        var created = function (ok2, res2) {
          if (!ok2) { fail(manual, res2); return; }
          request('SYNO.Core.EventScheduler', 'list', 1, {}, function (okList, tasks) {
            var present = false;
            if (okList && tasks && tasks.length) {
              for (var i = 0; i < tasks.length; i++) { if (tasks[i].task_name === task.task_name) { present = true; } }
            }
            if (!present) { fail(manual, res2); return; }
            request('SYNO.Core.EventScheduler', 'run', 1, { task_name: task.task_name }, function () {
              idle();
              step.taskDone = true;
              show("The scheduled task \"" + task.task_name + "\" is in place and was started. Press Next to continue.");
            });
          });
        };
        var plain = function () {
          var t = {};
          for (var k in task) { if (k !== 'SynoConfirmPWToken') { t[k] = task[k]; } }
          request('SYNO.Core.EventScheduler', method, 1, t, created);
        };
        // A root task on DSM 7.2 goes through EventScheduler.Root with the password
        // token; any other task, and a root one on DSM 7.0/7.1 (no token, no .Root),
        // through EventScheduler. A missing .Root (102, 103, 104) falls back too.
        if (!task.SynoConfirmPWToken) { plain(); return; }
        request('SYNO.Core.EventScheduler.Root', method, 1, task, function (ok2, res2) {
          var code = codeOf(res2);
          if (!ok2 && (code === 102 || code === 103 || code === 104)) { plain(); return; }
          created(ok2, res2);
        });
      });
    };
    if (!asRoot) { save(true, null); return false; }
    // DSM 7.2 answers PasswordConfirm version 2 with the token; DSM 7.0/7.1 only
    // have version 1, which proves the password and gives none.
    var confirm = function (version, cb) { request('SYNO.Core.User.PasswordConfirm', 'auth', version, { password: pw }, cb); };
    confirm(2, function (ok, res) {
      if (!ok && codeOf(res) === 104) { confirm(1, save); return; }
      save(ok, res);
    });
    return false;
  } catch (e) {
    idle();
    show(manual + ' (' + e + ')');
    return false;
  }
}
