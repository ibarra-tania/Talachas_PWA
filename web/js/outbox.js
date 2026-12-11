/**
 * API que Dart consume con `dart:js_interop` (lib/core/platform/puente_web_js.dart):
 *
 *   talachas.outbox.enqueue(json)   → guarda la operación y registra un `sync`.
 *   talachas.outbox.setSession(jwt) → comparte el JWT con el SW (null = logout).
 *   talachas.outbox.supportsSync()  → ¿hay Background Sync API?
 *   talachas.outbox.flush()         → reintento manual (Safari/Firefox).
 *   talachas.push.subscribe(vapid)  → suscripción Web Push → JSON | null.
 *   talachas.push.status()          → "granted" | "denied" | "default" | "no_soportado".
 *   talachas.push.unsubscribe()     → endpoint cancelado | null.
 */
(function () {
  "use strict";

  var TAG = "talachas-outbox";
  var idb = window.talachasIdb;

  function swListo() {
    return "serviceWorker" in navigator ? navigator.serviceWorker.ready : Promise.reject(new Error("sin SW"));
  }

  function soportaSync() {
    return "serviceWorker" in navigator && "SyncManager" in window;
  }

  function enqueue(json) {
    var op = JSON.parse(json);
    op.intentos = 0;
    return idb.agregar("outbox", op).then(function () {
      if (!soportaSync()) return;
      return swListo().then(function (reg) { return reg.sync.register(TAG); });
    });
  }

  function setSession(token) {
    var p = idb.poner("meta", token || null, "jwt");
    if (!token && navigator.serviceWorker && navigator.serviceWorker.controller) {
      // Privacidad: al cerrar sesión se purga la caché de respuestas de la API.
      navigator.serviceWorker.controller.postMessage({ tipo: "LOGOUT" });
    }
    return p;
  }

  function flush() {
    if (!navigator.onLine) return Promise.resolve();
    return swListo().then(function (reg) {
      if (reg.active) reg.active.postMessage({ tipo: "FLUSH_OUTBOX" });
    }).catch(function () {});
  }

  function b64AUint8(base64) {
    var relleno = "=".repeat((4 - (base64.length % 4)) % 4);
    var crudo = atob((base64 + relleno).replace(/-/g, "+").replace(/_/g, "/"));
    var salida = new Uint8Array(crudo.length);
    for (var i = 0; i < crudo.length; i++) salida[i] = crudo.charCodeAt(i);
    return salida;
  }

  function pushStatus() {
    if (!("serviceWorker" in navigator) || !("PushManager" in window) || !("Notification" in window)) {
      return "no_soportado";
    }
    return Notification.permission;
  }

  function subscribe(vapidKey) {
    if (pushStatus() === "no_soportado" || !vapidKey) return Promise.resolve(null);
    return Notification.requestPermission().then(function (permiso) {
      if (permiso !== "granted") return null;
      return swListo().then(function (reg) {
        return reg.pushManager.getSubscription().then(function (existente) {
          return existente || reg.pushManager.subscribe({
            userVisibleOnly: true,
            applicationServerKey: b64AUint8(vapidKey),
          });
        });
      }).then(function (sub) {
        var j = sub.toJSON();
        return JSON.stringify({ endpoint: j.endpoint, p256dh: j.keys.p256dh, auth: j.keys.auth });
      });
    }).catch(function () { return null; });
  }

  function unsubscribe() {
    if (pushStatus() === "no_soportado") return Promise.resolve(null);
    return swListo().then(function (reg) {
      return reg.pushManager.getSubscription().then(function (sub) {
        if (!sub) return null;
        var endpoint = sub.endpoint;
        return sub.unsubscribe().then(function (ok) { return ok ? endpoint : null; });
      });
    }).catch(function () { return null; });
  }

  window.addEventListener("online", flush);

  // Se fusiona: js/instalar.js ya dejó `talachas.instalar`.
  window.talachas = window.talachas || {};
  window.talachas.outbox = { enqueue: enqueue, setSession: setSession, supportsSync: soportaSync, flush: flush };
  window.talachas.push = { status: pushStatus, subscribe: subscribe, unsubscribe: unsubscribe };
})();
