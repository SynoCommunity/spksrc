{
  // spksrc:root-scheduled-task -- deactivate_v2 of the step (install and upgrade wizards).
  // The task and the step title are filled in by spksrc.spk/root-task/steps.jq.
  var step = arguments[0], wizard = arguments[1], action = arguments[2];
  var owner = step.owner || wizard;
  var title = "@TITLE@";
  var show = function (text) {
    try { if (owner.getMsgBox) { owner.getMsgBox().alert(title, text); return; } } catch (ignore) {}
    window.alert(text);
  };
  var idle = function () { try { if (owner.clearStatusBusy) { owner.clearStatusBusy(); } } catch (ignore) {} };
  var manual = "DSM did not create the task. Untick the box and follow the manual steps below.";
  try {
    if (action !== 'next' || step.rootTaskDone) { return true; }
    var form = step.getForm();
    var box = form.findField('root_task_create');
    var pwField = form.findField('root_task_password');
    // The password never leaves this step: the field is emptied before the wizard
    // goes on, so it is not handed to the package scripts with the other answers.
    if (!box || !box.getValue()) { if (pwField) { pwField.setValue(''); } step.rootTaskDone = true; return true; }
    var pw = pwField ? pwField.getValue() : '';
    if (!pw) { show("Enter your password, or untick the box to set the task up by hand."); return false; }
    pwField.setValue('');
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
    // DSM 7.2 answers version 2 with the token EventScheduler.Root wants. DSM 7.0/7.1
    // only have version 1 and no .Root API: there the check proves the password and
    // the task is created through EventScheduler, as their Task Scheduler does.
    var confirm = function (version, cb) { request('SYNO.Core.User.PasswordConfirm', 'auth', version, { password: pw }, cb); };
    var after = function (ok, res) {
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
              step.rootTaskDone = true;
              show("The scheduled task \"" + task.task_name + "\" is in place and was started. Press Next to continue.");
            });
          });
        };
        var legacy = function () {
          var plain = {};
          for (var k in task) { if (k !== 'SynoConfirmPWToken') { plain[k] = task[k]; } }
          request('SYNO.Core.EventScheduler', method, 1, plain, created);
        };
        if (!task.SynoConfirmPWToken) { legacy(); return; }
        // A missing .Root (102: no such API, 103/104: method or version) falls back.
        request('SYNO.Core.EventScheduler.Root', method, 1, task, function (ok2, res2) {
          var code = codeOf(res2);
          if (!ok2 && (code === 102 || code === 103 || code === 104)) { legacy(); return; }
          created(ok2, res2);
        });
      });
    };
    confirm(2, function (ok, res) {
      if (!ok && codeOf(res) === 104) { confirm(1, after); return; }
      after(ok, res);
    });
    return false;
  } catch (e) {
    idle();
    show(manual + ' (' + e + ')');
    return false;
  }
}
