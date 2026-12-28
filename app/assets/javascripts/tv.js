(function () {
  "use strict";
  var body = document.body;
  var state = body.getAttribute("data-state");
  var version = body.getAttribute("data-version");
  var status = document.getElementById("connection");
  var busy = false;

  function offline() {
    busy = false;
    status.textContent = "Sin conexión. Reintentando…";
  }

  function check() {
    if (busy) return;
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
      status.textContent = "";
      if (update.state === "reset" && !navigator.cookieEnabled) {
        status.textContent = "Activá las cookies del navegador para vincular la TV.";
        return;
      }
      if (update.state !== state || update.version !== version) window.location.replace("/tv");
    };
    xhr.send();
  }

  window.setInterval(check, state === "waiting" ? 4000 : 15000);
  window.addEventListener("online", check);
  document.addEventListener("visibilitychange", function () { if (!document.hidden) check(); });
})();
