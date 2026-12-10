{
  // spksrc:scheduled-task -- deactivate_v2 of the step (install and upgrade wizards).
  // Create one temporary root boot-up task that runs immediately, then let it create
  // the real tasks after the package is installed and delete itself. If the wizard is
  // canceled, the guard times out and deletes itself without creating permanent tasks.
  var step = arguments[0], wizard = arguments[1], action = arguments[2];
  var owner = step.owner || wizard;
  var title = "@TITLE@";
  var asRoot = @AS_ROOT@;
  var guard = @GUARD@;
  var T = @TEXTS@;
  var withCode = function (text, e) { return text.replace("{code}", e ? " [" + e.code + (e.errors ? " " + JSON.stringify(e.errors) : "") + "]" : ""); };
  var show = function (text) {
    try { if (owner.getMsgBox) { owner.getMsgBox().alert(title, text); return; } } catch (ignore) {}
    window.alert(text);
  };
  var idle = function () { try { if (owner.clearStatusBusy) { owner.clearStatusBusy(); } } catch (ignore) {} };
  var manualStep = null;
  try {
    var ids = owner.customuiIds || [];
    for (var m = 0; m < ids.length; m++) {
      var candidate = owner.getStep(ids[m]);
      if (candidate && candidate.headline === "@MANUAL_TITLE@") { manualStep = candidate; }
    }
  } catch (ignore) {}
  var route = function (created) {
    step.tasksCreated = created;
    if (!manualStep) { return null; }
    step.nextId = created ? (manualStep.nextId || 'applyStep') : manualStep.itemId;
    return step.nextId;
  };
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
    if (!box || !box.getValue()) { if (pwField) { pwField.setValue(''); } route(false); step.taskDone = true; return true; }
    var pw = '';
    if (asRoot) {
      pw = pwField ? pwField.getValue() : '';
      if (!pw) { show(T.enter_password); return false; }
      pwField.setValue('');
    }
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
    var errOf = function (r) { if (!r) { return null; } if (r.code) { return r; } return r.error && r.error.code ? r.error : null; };
    var codeOf = function (r) { var e = errOf(r); return e ? e.code : 0; };
    var confirmedOnce = '';
    var done = function () { pw = ''; idle(); var target = route(true); step.taskDone = true; goOn(target); };
    try { if (owner.setStatusBusy) { owner.setStatusBusy(); } } catch (ignore) {}
    if (!guard) { done(); return false; }

    var task = { task_name: guard.name, owner: {"0": guard.owner}, event: 'bootup',
                 enable: true, depend_on_task: '', notify_enable: false, notify_mail: '',
                 notify_if_error: false, description: guard.name, operation_type: 'script',
                 operation: guard.script };

    var finish = function () {
      request('SYNO.Core.EventScheduler', 'list', 1, {}, function (okList, listed) {
        var found = false;
        if (okList && listed && listed.length) {
          for (var i = 0; i < listed.length; i++) {
            if (listed[i].task_name === guard.name) { found = true; }
          }
        }
        if (!found) { notCreated(null); return; }
        request('SYNO.Core.EventScheduler', 'run', 1, { task_name: guard.name }, function (ok, res) {
          if (!ok) { show('Install guard run failed: ' + JSON.stringify(res)); }
          done();
        });
      });
    };
    var save = function (token) {
      request('SYNO.Core.EventScheduler', 'get', 1, { task_name: guard.name }, function (okGet, existing) {
        var exists = !!(okGet && existing && existing.task_name === guard.name);
        if (exists) { task.old_task_name = guard.name; }
        var method = exists ? 'set' : 'create';
        var plain = function () { request('SYNO.Core.EventScheduler', method, 1, task, function (ok, res) { if (!ok) { notCreated(res); return; } finish(); }); };
        if (!token) { plain(); return; }
        var withToken = {};
        for (var k in task) { withToken[k] = task[k]; }
        withToken.SynoConfirmPWToken = token;
        request('SYNO.Core.EventScheduler.Root', method, 1, withToken, function (ok, res) {
          var code = codeOf(res);
          if (!ok && (code === 102 || code === 103 || code === 104)) { plain(); return; }
          if (!ok) { notCreated(res); return; }
          finish();
        });
      });
    };
    var begin = function (token) {
      // Remove a stale guard from an earlier canceled or failed wizard first.
      // Only delete when it exists: DSM 6 EventScheduler can crash deleting none.
      request('SYNO.Core.EventScheduler', 'get', 1, { task_name: guard.name }, function (ok, found) {
        var exists = !!(ok && found && found.task_name === guard.name);
        if (!exists) { save(token); return; }
        request('SYNO.Core.EventScheduler', 'delete', 1, { task_name: guard.name },
                function () { save(token); });
      });
    };
    if (!asRoot || confirmedOnce === 'no-token') { begin(null); return false; }
    var confirmed = function (ok, res) {
      if (!ok) {
        pw = ''; idle();
        var e = errOf(res);
        show(withCode(T.wrong_password, e));
        return;
      }
      var token = res && res.SynoConfirmPWToken ? res.SynoConfirmPWToken : null;
      confirmedOnce = token ? 'token' : 'no-token';
      begin(token);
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
