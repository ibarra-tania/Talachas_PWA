/**
 * Instalación de la PWA ("Descargar la app") desde el enlace web.
 *
 * Se carga SIN `defer` y antes que Flutter: `beforeinstallprompt` puede
 * dispararse muy pronto y, si nadie lo captura, Chrome lo pierde.
 *
 * API que Dart consume (lib/core/platform/puente_web_js.dart):
 *
 *   talachas.instalar.estado()   → "instalada" | "disponible" | "ios" | "manual" | "no"
 *   talachas.instalar.mostrar()  → Promise<"aceptada" | "rechazada" | "no">
 *   talachas.instalar.alCambiar(fn) → avisa cuando cambia el estado
 *
 *   "disponible": Chrome/Edge/Samsung ofrecen el diálogo nativo.
 *   "ios":        Safari en iPhone/iPad (Compartir → Agregar a inicio).
 *   "manual":     móvil sin diálogo nativo (menú ⋮ → Instalar app).
 */
(function () {
  "use strict";

  var aviso = null;      // evento beforeinstallprompt diferido
  var instalada = false;
  var oyentes = [];

  function enModoApp() {
    return instalada ||
      window.navigator.standalone === true ||
      (window.matchMedia && window.matchMedia("(display-mode: standalone)").matches);
  }

  function esIOS() {
    var ua = navigator.userAgent || "";
    return /iphone|ipad|ipod/i.test(ua) ||
      (navigator.platform === "MacIntel" && navigator.maxTouchPoints > 1); // iPadOS
  }

  function esMovil() {
    return /android|mobi/i.test(navigator.userAgent || "");
  }

  function estado() {
    if (enModoApp()) return "instalada";
    if (aviso) return "disponible";
    if (esIOS()) return "ios";
    if (esMovil()) return "manual";
    return "no";
  }

  function avisar() {
    oyentes.forEach(function (fn) { try { fn(); } catch (_) { /* oyente roto */ } });
  }

  window.addEventListener("beforeinstallprompt", function (e) {
    e.preventDefault(); // mostramos nuestro propio botón
    aviso = e;
    avisar();
  });

  window.addEventListener("appinstalled", function () {
    instalada = true;
    aviso = null;
    avisar();
  });

  function mostrar() {
    if (!aviso) return Promise.resolve("no");
    var e = aviso;
    aviso = null; // el evento solo se puede usar una vez
    return e.prompt()
      .then(function () { return e.userChoice; })
      .then(function (r) {
        avisar();
        return r && r.outcome === "accepted" ? "aceptada" : "rechazada";
      })
      .catch(function () { avisar(); return "no"; });
  }

  /** Dispositivo del visitante, para el botón "Descargar app". */
  function plataforma() {
    if (esIOS()) return "ios";
    if (/android/i.test(navigator.userAgent || "")) return "android";
    if (esMovil()) return "movil";
    return "escritorio";
  }

  window.talachas = window.talachas || {};
  window.talachas.instalar = {
    plataforma: plataforma,
    estado: estado,
    mostrar: mostrar,
    alCambiar: function (fn) { if (typeof fn === "function") oyentes.push(fn); },
  };
})();
