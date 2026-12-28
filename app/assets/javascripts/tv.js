(function () {
  "use strict";
  var body = document.body;
  var state = body.getAttribute("data-state");
  var version = body.getAttribute("data-version");
  var status = document.getElementById("connection");
  var clock = document.getElementById("clock");
  var expiry = Number(body.getAttribute("data-expires"));
  var deadline = expiry ? Date.now() + expiry * 1000 : Infinity;
  var pending, wakeLock, lastContact = 0;
  var opened = Date.now();

  if ("serviceWorker" in navigator) {
    navigator.serviceWorker.register("/service-worker.js").catch(function () {});
  }

  function keepAwake() {
    if (document.hidden || !navigator.wakeLock || (wakeLock && !wakeLock.released)) return;
    navigator.wakeLock.request("screen").then(function (lock) {
      wakeLock = lock;
    }).catch(function () {});
  }

  function conceal() {
    body.className = "safe";
  }

  function suspend() {
    if (pending) pending.abort();
    pending = null;
    conceal();
  }

  function offline() {
    suspend();
    status.textContent = body.getAttribute("data-offline");
  }

  function check() {
    if (pending || document.hidden) return;
    var xhr = pending = new XMLHttpRequest();
    xhr.open("GET", "/tv/status");
    xhr.timeout = 8000;
    xhr.onerror = xhr.ontimeout = offline;
    xhr.onload = function () {
      pending = null;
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
      body.setAttribute("data-tv-ready", "true");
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
  window.addEventListener("pagehide", suspend);
  window.addEventListener("pageshow", check);
  document.addEventListener("visibilitychange", function () {
    if (document.hidden) suspend();
    else {
      keepAwake();
      check();
    }
  });
  keepAwake();
  check();
})();
