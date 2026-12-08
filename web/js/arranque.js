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

  window.addEventListener("load", function () {
    navigator.serviceWorker
      .register("sw.js", { scope: "./" })
      .then(function (reg) {
        // Nueva versión instalada mientras la app estaba abierta.
        reg.addEventListener("updatefound", function () {
          var nuevo = reg.installing;
          if (!nuevo) return;
          nuevo.addEventListener("statechange", function () {
            if (nuevo.state === "installed" && navigator.serviceWorker.controller) {
              window.dispatchEvent(new CustomEvent("talachas-actualizacion"));
            }
          });
        });
      })
      .catch(function (e) { console.warn("SW no registrado", e); });

    // Reintenta la bandeja pendiente al abrir (navegadores sin Background Sync).
    if (window.talachas && window.talachas.outbox) window.talachas.outbox.flush();
  });

  // Recarga una sola vez cuando el nuevo SW toma el control.
  var recargado = false;
  navigator.serviceWorker.addEventListener("controllerchange", function () {
    if (recargado) return;
    recargado = true;
    window.location.reload();
  });
})();
