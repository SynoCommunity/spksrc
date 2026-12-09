{
  // spksrc:scheduled-task -- deactivate_v2 of the step (install and upgrade wizards).
  // The tasks, whether they run as root, and the step title come from steps.jq.
  // Created: the wizard goes on by itself, past the manual setup page. Not created (box
  // unticked, or DSM refused): the manual setup page comes next. A wrong or missing
  // password keeps this page, to type it again. The route is this step's nextId, as
  // DSM's wizard (step.owner) reads it, and goNext(<step id>) moves on.
  var step = arguments[0], wizard = arguments[1], action = arguments[2];
  var owner = step.owner || wizard;
  var title = "@TITLE@";
  var asRoot = @AS_ROOT@;
  // The messages, in the language of this wizard file (texts/<lang>.json).
  var T = @TEXTS@;
  var withCode = function (text, e) { return text.replace("{code}", e ? " [" + e.code + (e.errors ? " " + JSON.stringify(e.errors) : "") + "]" : ""); };
  var show = function (text) {
    try { if (owner.getMsgBox) { owner.getMsgBox().alert(title, text); return; } } catch (ignore) {}
    window.alert(text);
  };
  var idle = function () { try { if (owner.clearStatusBusy) { owner.clearStatusBusy(); } } catch (ignore) {} };
  // The manual setup page, found by its title among the package's steps.
  var manualStep = null;
  try {
    var ids = owner.customuiIds || [];
    for (var m = 0; m < ids.length; m++) {
      var candidate = owner.getStep(ids[m]);
      if (candidate && candidate.headline === "@MANUAL_TITLE@") { manualStep = candidate; }
    }
  } catch (ignore) {}
  // Next leads to the manual setup page, or past it once the tasks are created.
  var route = function (created) {
    step.tasksCreated = created;
    if (!manualStep) { return null; }
    step.nextId = created ? (manualStep.nextId || 'applyStep') : manualStep.itemId;
    return step.nextId;
  };
  // Moves on as the Next button would, once this step lets it (taskDone).
  var goOn = function (target) {
    if (target && owner.goNext) {
      setTimeout(function () { try { owner.goNext(target); } catch (e) { show(T.press_next); } }, 0);
    } else { show(T.press_next); }
  };
  try {
    if (action !== 'next' || step.taskDone) { return true; }
    var form = step.getForm();
    var box = form.findField('scheduled_task_create');
    var pwField = form.findField('scheduled_task_password');
    // The password never leaves this step: the field is emptied before the wizard
    // goes on, so it is not handed to the package scripts with the other answers.
    // Unticked: by hand, on the manual setup page.
    if (!box || !box.getValue()) { if (pwField) { pwField.setValue(''); } route(false); step.taskDone = true; return true; }
    var pw = '';
    if (asRoot) {
      pw = pwField ? pwField.getValue() : '';
      if (!pw) { show(T.enter_password); return false; }
      pwField.setValue('');
    }
    // DSM refused the tasks: say why, then show the manual setup page.
    var notCreated = function (r) {
      pw = '';
      idle();
      var e = errOf(r);
      var target = route(false);
      step.taskDone = true;
      show(withCode(T.not_created, e));
      goOn(target);
    };
    var request = function (api, method, version, params, cb) {
      var call = { api: api, method: method, version: version, params: params, scope: step,
        callback: function (success, response) {
          try { cb(success, response); } catch (e) { notCreated({ code: String(e) }); }
        } };
      if (owner.sendWebAPI) { owner.sendWebAPI(call); }
      else if (step.sendWebAPI) { step.sendWebAPI(call); }
      else if (window.SYNO && SYNO.API && SYNO.API.Request) { SYNO.API.Request(call); }
      else { throw new Error('no DSM WebAPI client in this window'); }
    };
    // DSM's WebAPI clients hand errors over either as { code } or as { error: { code } }.
    var errOf = function (r) { if (!r) { return null; } if (r.code) { return r; } return r.error && r.error.code ? r.error : null; };
    var codeOf = function (r) { var e = errOf(r); return e ? e.code : 0; };
    var tasks = @TASKS@;
    try { if (owner.setStatusBusy) { owner.setStatusBusy(); } } catch (ignore) {}
    // Once every task is saved: check they are all listed, run the boot-up one, go on.
    var finish = function () {
      pw = '';
      request('SYNO.Core.EventScheduler', 'list', 1, {}, function (okList, listed) {
        var names = {};
        if (okList && listed && listed.length) { for (var i = 0; i < listed.length; i++) { names[listed[i].task_name] = true; } }
        var boot = null;
        for (var j = 0; j < tasks.length; j++) {
          if (!names[tasks[j].task_name]) { notCreated(null); return; }
          if (tasks[j].event === 'bootup') { boot = tasks[j].task_name; }
        }
        var done = function () { idle(); var target = route(true); step.taskDone = true; goOn(target); };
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
          var saved = function (ok2, res2) { if (!ok2) { notCreated(res2); return; } save(n + 1); };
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
      // password and gives none; DSM 6 may not have the API at all (102), and then lets an
      // administrator create the task as 7.0/7.1 do. A refused password keeps this page.
      var confirmed = function (ok, res) {
        if (!ok) {
          pw = ''; idle();
          var e = errOf(res);
          show(withCode(T.wrong_password, e));
          return;
        }
        var token = res && res.SynoConfirmPWToken ? res.SynoConfirmPWToken : null;
        confirmedOnce = token ? 'token' : 'no-token';
        store(token);
      };
      var noApi = function (res) { var c = codeOf(res); return c === 102 || c === 103 || c === 104; };
      request('SYNO.Core.User.PasswordConfirm', 'auth', 2, { password: pw }, function (ok, res) {
        if (!ok && codeOf(res) === 102) { confirmed(true, null); return; }
        if (!ok && codeOf(res) === 104) {
          request('SYNO.Core.User.PasswordConfirm', 'auth', 1, { password: pw }, function (ok1, res1) {
            if (!ok1 && noApi(res1)) { confirmed(true, null); return; }
            confirmed(ok1, res1);
          });
          return;
        }
        confirmed(ok, res);
      });
    };
    var confirmedOnce = '';
    save(0);
    return false;
  } catch (e) {
    idle();
    var fallback = route(false);
    step.taskDone = true;
    show(withCode(T.not_created, { code: String(e) }));
    goOn(fallback);
    return false;
  }
}
