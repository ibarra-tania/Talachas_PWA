// Plantilla de arranque de Flutter Web (Flutter >= 3.22).
// Los tokens {{...}} los sustituye `flutter build web`.
//
// Se omite `serviceWorkerSettings` a propósito: el Service Worker por
// defecto de Flutter está deprecado y Talachas registra el suyo (sw.js)
// con estrategias de caché por tipo de recurso (ver js/arranque.js).
{{flutter_js}}
{{flutter_build_config}}

_flutter.loader.load({
  config: {
    // CanvasKit servido desde nuestro dominio (no gstatic): cacheable por el SW,
    // compatible con la CSP y disponible offline.
    canvasKitBaseUrl: "canvaskit/",
  },
  onEntrypointLoaded: async (engineInitializer) => {
    const appRunner = await engineInitializer.initializeEngine();
    await appRunner.runApp();
  },
});
