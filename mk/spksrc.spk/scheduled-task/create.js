{
  // spksrc:scheduled-task -- deactivate_v2 of the step (install and upgrade wizards).
  // The tasks, whether they run as root, and the step title come from steps.jq.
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
    var tasks = @TASKS@;
    try { if (owner.setStatusBusy) { owner.setStatusBusy(); } } catch (ignore) {}
    // Once every task is saved: check they are all listed, then run the boot-up one.
    var finish = function () {
      pw = '';
      request('SYNO.Core.EventScheduler', 'list', 1, {}, function (okList, listed) {
        var names = {};
        if (okList && listed && listed.length) { for (var i = 0; i < listed.length; i++) { names[listed[i].task_name] = true; } }
        var boot = null, all = [];
        for (var j = 0; j < tasks.length; j++) {
          if (!names[tasks[j].task_name]) { fail(manual); return; }
          if (tasks[j].event === 'bootup') { boot = tasks[j].task_name; }
          all.push('"' + tasks[j].task_name + '"');
        }
        var done = function () {
          idle();
          step.taskDone = true;
          show("The scheduled tasks " + all.join(" and ") + " are in place" + (boot ? ", and \"" + boot + "\" was started" : "") + ". Press Next to continue.");
        };
        if (boot) { request('SYNO.Core.EventScheduler', 'run', 1, { task_name: boot }, done); } else { done(); }
      });
    };
    // Saves tasks[n], then the next. A root task on DSM 7.2 goes through
    // EventScheduler.Root with a password token, asked for each task; any other task,
    // and a root one on DSM 7.0/7.1 (no token, no .Root), through EventScheduler.
    var save = function (n) {
      if (n === tasks.length) { finish(); return; }
      var task = tasks[n];
      var store = function (token) {
        // get answers success with no data for a task that does not exist: "exists"
        // means get returned it, and the result is checked with list at the end.
        request('SYNO.Core.EventScheduler', 'get', 1, { task_name: task.task_name }, function (okGet, found) {
          var exists = !!(okGet && found && found.task_name === task.task_name);
          if (exists) { task.old_task_name = task.task_name; }
          var method = exists ? 'set' : 'create';
          var saved = function (ok2, res2) { if (!ok2) { pw = ''; fail(manual, res2); return; } save(n + 1); };
          var plain = function () { request('SYNO.Core.EventScheduler', method, 1, task, saved); };
          if (!token) { plain(); return; }
          var withToken = {};
          for (var k in task) { withToken[k] = task[k]; }
          withToken.SynoConfirmPWToken = token;
          // A missing .Root (102: no such API, 103/104: method or version) falls back.
          request('SYNO.Core.EventScheduler.Root', method, 1, withToken, function (ok2, res2) {
            var code = codeOf(res2);
            if (!ok2 && (code === 102 || code === 103 || code === 104)) { plain(); return; }
            saved(ok2, res2);
          });
        });
      };
      // Without a token (DSM 7.0/7.1), the password was proved once: nothing to ask again.
      if (!asRoot || confirmedOnce === 'no-token') { store(null); return; }
      // DSM 7.2 answers PasswordConfirm version 2 with the token, asked for each root
      // task as it may serve once; DSM 7.0/7.1 only have version 1, which proves the
      // password and gives none.
      var confirmed = function (ok, res) {
        if (!ok) { pw = ''; fail("DSM did not accept the password.", res); return; }
        var token = res && res.SynoConfirmPWToken ? res.SynoConfirmPWToken : null;
        confirmedOnce = token ? 'token' : 'no-token';
        store(token);
      };
      request('SYNO.Core.User.PasswordConfirm', 'auth', 2, { password: pw }, function (ok, res) {
        if (!ok && codeOf(res) === 104) { request('SYNO.Core.User.PasswordConfirm', 'auth', 1, { password: pw }, confirmed); return; }
        confirmed(ok, res);
      });
    };
    var confirmedOnce = '';
    save(0);
    return false;
  } catch (e) {
    idle();
    show(manual + ' (' + e + ')');
    return false;
  }
}
