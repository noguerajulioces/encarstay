(function () {
  "use strict";
  var body = document.body;
  var state = body.getAttribute("data-state");
  var version = body.getAttribute("data-version");
  var status = document.getElementById("connection");
  var clock = document.getElementById("clock");
  var expiry = Number(body.getAttribute("data-expires"));
  var deadline = expiry ? Date.now() + expiry * 1000 : Infinity;
  var busy = false, lastContact = 0;
  var opened = Date.now();

  function conceal() {
    body.className = "safe";
  }

  function offline() {
    busy = false;
    conceal();
    status.textContent = body.getAttribute("data-offline");
  }

  function check() {
    if (busy || document.hidden) return;
    busy = true;
    var xhr = new XMLHttpRequest();
    xhr.open("GET", "/tv/status");
    xhr.timeout = 8000;
    xhr.onerror = xhr.ontimeout = offline;
    xhr.onload = function () {
      busy = false;
      if (xhr.status !== 200) return offline();
      var update;
      try { update = JSON.parse(xhr.responseText); } catch (e) { return offline(); }
      if (update.state === "reset" && state === "waiting" && Date.now() - opened < 30000) {
        status.textContent = "Activá las cookies del navegador para vincular la TV.";
        return;
      }
      if (update.state !== state || update.version !== version) {
        conceal();
        window.location.replace("/tv");
        return;
      }
      status.textContent = "";
      lastContact = Date.now();
      if (clock) clock.textContent = update.clock;
      if (!document.hidden && lastContact < deadline) body.className = "";
    };
    xhr.send();
  }

  window.setInterval(check, state === "waiting" ? 4000 : 15000);
  window.setInterval(function () {
    if (Date.now() >= deadline || Date.now() - lastContact > 30000) conceal();
  }, 1000);
  window.addEventListener("online", check);
  window.addEventListener("offline", offline);
  window.addEventListener("pagehide", conceal);
  window.addEventListener("pageshow", check);
  document.addEventListener("visibilitychange", function () {
    if (document.hidden) conceal();
    else check();
  });
  check();
})();
