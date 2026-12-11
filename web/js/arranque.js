/**
 * Arranque de la PWA:
 *  1. Retira el App Shell estático en el primer frame de Flutter.
 *  2. Registra el Service Worker propio (sw.js) tras la carga, para no
 *     competir por ancho de banda con el primer render.
 *  3. Avisa cuando hay una versión nueva lista y la activa al recargar.
 */
(function () {
  "use strict";

  window.addEventListener("flutter-first-frame", function () {
    var shell = document.getElementById("shell");
    if (!shell) return;
    shell.classList.add("oculto");
    setTimeout(function () { shell.remove(); }, 300);
  });

  if (!("serviceWorker" in navigator)) return;

  var registro = null;
  var hayActualizacion = false;
  var oyentesActualizacion = [];

  function avisarActualizacion() {
    hayActualizacion = true;
    window.dispatchEvent(new CustomEvent("talachas-actualizacion"));
    oyentesActualizacion.forEach(function (fn) { try { fn(); } catch (_) { /* oyente roto */ } });
  }

  window.talachas = window.talachas || {};
  window.talachas.sw = {
    alHaberActualizacion: function (fn) {
      if (typeof fn !== "function") return;
      oyentesActualizacion.push(fn);
      if (hayActualizacion) { try { fn(); } catch (_) { /* oyente roto */ } }
    },
    activarActualizacion: function () {
      if (!registro || !registro.waiting) return Promise.resolve();
      registro.waiting.postMessage({ tipo: "SKIP_WAITING" });
      return Promise.resolve();
    },
  };

  window.addEventListener("load", function () {
    navigator.serviceWorker
      .register("sw.js", { scope: "./" })
      .then(function (reg) {
        registro = reg;
        if (reg.waiting && navigator.serviceWorker.controller) {
          avisarActualizacion();
        }
        // Nueva versión instalada mientras la app estaba abierta.
        reg.addEventListener("updatefound", function () {
          var nuevo = reg.installing;
          if (!nuevo) return;
          nuevo.addEventListener("statechange", function () {
            if (nuevo.state === "installed" && navigator.serviceWorker.controller) {
              avisarActualizacion();
            }
          });
        });
      })
      .catch(function (e) { console.warn("SW no registrado", e); });

    // Reintenta la bandeja pendiente al abrir (navegadores sin Background Sync).
    if (window.talachas && window.talachas.outbox) window.talachas.outbox.flush();
  });

  // Recarga una sola vez cuando una versión NUEVA toma el control.
  // En la primera visita no hay controlador previo: el SW reclama la página
  // (clients.claim) y eso también dispara controllerchange. Recargar ahí
  // reiniciaba la app a los pocos segundos: se cerraba "Descargar app",
  // `/descargar` la volvía a abrir y se perdía el aviso de instalación.
  var habiaControlador = !!navigator.serviceWorker.controller;
  var recargado = false;
  navigator.serviceWorker.addEventListener("controllerchange", function () {
    if (!habiaControlador) { habiaControlador = true; return; }
    if (recargado) return;
    recargado = true;
    window.location.reload();
  });
})();
