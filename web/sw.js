/**
 * Talachas · Service Worker
 * ---------------------------------------------------------------------------
 * Estrategias por tipo de recurso:
 *
 *  | Recurso                                   | Estrategia               |
 *  |-------------------------------------------|--------------------------|
 *  | App Shell (index, bootstrap, main.dart.js)| Precache + Cache-First   |
 *  | CanvasKit/skwasm (.wasm), assets, fuentes | Cache-First              |
 *  | Fotos firmadas de Storage                 | Cache-First (LRU 200)    |
 *  | Vistas públicas de perfil (REST GET)      | Stale-While-Revalidate   |
 *  | Resto de API Supabase (REST GET)          | Network-First (3 s) + caché |
 *  | Auth, Functions, POST/PATCH/DELETE        | Solo red (nunca caché)   |
 *  | Navegación                                | Network-First → shell → offline.html |
 *
 * Además: Background Sync de la bandeja `outbox` (confirmaciones offline),
 * Web Push y limpieza de caché de API al cerrar sesión.
 *
 * `tool/stamp_sw.mjs` sustituye __BUILD_ID__ y __PRECACHE__ en el build.
 */
/* eslint-env serviceworker */
"use strict";

importScripts("js/idb.js");

const BUILD_ID = "__BUILD_ID__";
const PRECACHE = /* __PRECACHE__ */ ["./", "index.html", "offline.html", "manifest.json", "flutter_bootstrap.js",
  "main.dart.js", "js/idb.js", "js/outbox.js", "js/arranque.js", "js/instalar.js", "js/imagen.js", "favicon.png", "icons/Icon-192.png"];

const C = {
  shell: `talachas-shell-${BUILD_ID}`,
  estaticos: `talachas-estaticos-${BUILD_ID}`,
  perfiles: "talachas-perfiles-v1",
  api: "talachas-api-v1",
  fotos: "talachas-fotos-v1",
};
const VIGENTES = new Set(Object.values(C));
const TAG_OUTBOX = "talachas-outbox";
const LIMITE_FOTOS = 200;
const TIMEOUT_RED_MS = 3000;

const VISTAS_PUBLICAS = /\/rest\/v1\/(perfil_publico_view|trabajos_publicos_view|fotos_publicas_view|resenas_publicas_view|rpc\/buscar_maestros)/;

// ---------------------------------------------------------------------------
// Ciclo de vida
// ---------------------------------------------------------------------------
self.addEventListener("install", (event) => {
  event.waitUntil(
    caches.open(C.shell)
      .then((c) => c.addAll(PRECACHE.map((u) => new Request(u, { cache: "reload" }))))
      .then(() => self.skipWaiting()),
  );
});

self.addEventListener("activate", (event) => {
  event.waitUntil((async () => {
    const nombres = await caches.keys();
    await Promise.all(nombres.filter((n) => n.startsWith("talachas-") && !VIGENTES.has(n)).map((n) => caches.delete(n)));
    if (self.registration.navigationPreload) await self.registration.navigationPreload.enable();
    await self.clients.claim();
  })());
});

// ---------------------------------------------------------------------------
// Enrutamiento de peticiones
// ---------------------------------------------------------------------------
self.addEventListener("fetch", (event) => {
  const req = event.request;
  const url = new URL(req.url);

  if (req.method !== "GET") return; // escrituras: siempre a la red

  if (req.mode === "navigate") {
    event.respondWith(navegacion(event));
    return;
  }

  if (url.hostname.endsWith(".supabase.co")) {
    if (url.pathname.startsWith("/auth/") || url.pathname.startsWith("/functions/") ||
        url.pathname.startsWith("/realtime/")) return; // nunca cachear tokens ni RPC con efectos
    if (url.pathname.startsWith("/storage/v1/object/sign/") || url.pathname.startsWith("/storage/v1/object/public/")) {
      event.respondWith(cacheFirst(req, C.fotos, { sinQuery: true, limite: LIMITE_FOTOS }));
      return;
    }
    if (VISTAS_PUBLICAS.test(url.pathname)) {
      event.respondWith(staleWhileRevalidate(event, C.perfiles));
      return;
    }
    if (url.pathname.startsWith("/rest/v1/")) {
      event.respondWith(networkFirst(req, C.api));
      return;
    }
    return;
  }

  // Fuentes de reserva de Flutter Web (Roboto/Noto desde gstatic): inmutables.
  if (url.hostname === "fonts.gstatic.com") {
    event.respondWith(cacheFirst(req, C.estaticos));
    return;
  }

  if (url.origin === self.location.origin) {
    // El sitemap y robots cambian con los perfiles: siempre de la red.
    if (url.pathname === "/sitemap.xml" || url.pathname === "/robots.txt" || url.pathname === "/version.json" ||
        url.pathname.startsWith("/api/")) return;
    event.respondWith(cacheFirst(req, esShell(url) ? C.shell : C.estaticos));
  }
});

function esShell(url) {
  return PRECACHE.some((p) => url.pathname.endsWith(p.replace("./", "/")));
}

// ---------------------------------------------------------------------------
// Estrategias
// ---------------------------------------------------------------------------

/** Cache-First: recursos versionados o inmutables (CanvasKit, assets, fotos). */
async function cacheFirst(req, nombre, { sinQuery = false, limite = 0 } = {}) {
  const cache = await caches.open(nombre);
  // Las URL firmadas cambian el ?token= en cada firma; la ruta identifica la foto.
  const clave = sinQuery ? new Request(req.url.split("?")[0]) : req;
  const enCache = await cache.match(clave);
  if (enCache) return enCache;
  const resp = await fetch(req);
  if (resp.ok || resp.type === "opaque") {
    await cache.put(clave, resp.clone());
    if (limite) recortar(nombre, limite);
  }
  return resp;
}

/** Stale-While-Revalidate: perfil al instante desde caché y refresco en paralelo. */
async function staleWhileRevalidate(event, nombre) {
  const cache = await caches.open(nombre);
  const enCache = await cache.match(event.request);
  const red = fetch(event.request)
    .then((resp) => {
      if (resp.ok) cache.put(event.request, resp.clone());
      return resp;
    })
    .catch(() => undefined);
  if (enCache) {
    event.waitUntil(red); // revalida aunque ya respondimos
    return enCache;
  }
  return (await red) || respuestaOffline();
}

/** Network-First con timeout: datos frescos si hay red; caché si la obra no tiene señal. */
async function networkFirst(req, nombre) {
  const cache = await caches.open(nombre);
  try {
    const resp = await conTimeout(fetch(req), TIMEOUT_RED_MS);
    if (resp.ok) cache.put(req, resp.clone());
    return resp;
  } catch {
    return (await cache.match(req)) || respuestaOffline();
  }
}

/**
 * Navegación: red (con navigation preload) → App Shell en caché → offline.html.
 *
 * Toda ruta de la SPA (/, /?source=pwa, /m/<slug>, /directorio…) se resuelve
 * con el mismo index.html; por eso, sin red, cualquier URL —incluido el
 * start_url del manifest— responde 200 con el shell, que es lo que exige la
 * auditoría PWA ("start_url responde 200 sin conexión").
 */
async function navegacion(event) {
  try {
    const precargada = await event.preloadResponse;
    if (precargada) return precargada;
    return await conTimeout(fetch(event.request), TIMEOUT_RED_MS);
  } catch {
    const cache = await caches.open(C.shell);
    return (
      (await cache.match("index.html", { ignoreSearch: true })) ||
      (await cache.match("./", { ignoreSearch: true })) ||
      (await cache.match("offline.html"))
    );
  }
}

function conTimeout(promesa, ms) {
  return new Promise((resolve, reject) => {
    const t = setTimeout(() => reject(new Error("timeout")), ms);
    promesa.then((v) => { clearTimeout(t); resolve(v); }, (e) => { clearTimeout(t); reject(e); });
  });
}

function respuestaOffline() {
  return new Response(JSON.stringify({ error: "SIN_CONEXION" }), {
    status: 503,
    headers: { "Content-Type": "application/json" },
  });
}

async function recortar(nombre, max) {
  const cache = await caches.open(nombre);
  const claves = await cache.keys();
  for (let i = 0; i < claves.length - max; i++) await cache.delete(claves[i]); // FIFO ≈ LRU
}

// ---------------------------------------------------------------------------
// Background Sync: reenvía confirmaciones hechas sin señal (HU-05 offline)
// ---------------------------------------------------------------------------
self.addEventListener("sync", (event) => {
  if (event.tag === TAG_OUTBOX) event.waitUntil(vaciarOutbox());
});

async function vaciarOutbox() {
  const pendientes = await self.talachasIdb.todos("outbox");
  if (!pendientes.length) return;
  const jwt = await self.talachasIdb.leer("meta", "jwt");
  if (!jwt) throw new Error("sin sesión: reintentar después");

  let fallo = false;
  for (const op of pendientes) {
    try {
      const resp = await fetch(op.url, {
        method: "POST",
        headers: { "Content-Type": "application/json", Authorization: `Bearer ${jwt}` },
        body: JSON.stringify(op.body),
      });
      // 2xx (incluye ya_confirmado) y 4xx de negocio son definitivos.
      if (resp.status < 500 && resp.status !== 401) {
        await self.talachasIdb.borrar("outbox", op.id);
        const datos = await resp.json().catch(() => ({}));
        await notificarClientes({ tipo: "OUTBOX_ENVIADO", estado: datos.estado ?? null });
        if (resp.ok) {
          await self.registration.showNotification("Confirmación enviada", {
            body: "Tu confirmación del trabajo llegó al maestro.",
            icon: "icons/Icon-192.png",
            badge: "icons/badge-72.png",
            tag: `outbox-${op.id}`,
          });
        }
      } else {
        fallo = true;
      }
    } catch {
      fallo = true;
    }
  }
  if (fallo) throw new Error("reintentar"); // el navegador reprograma el sync con backoff
}

async function notificarClientes(msg) {
  const clientes = await self.clients.matchAll({ includeUncontrolled: true });
  clientes.forEach((c) => c.postMessage(msg));
}

// ---------------------------------------------------------------------------
// Web Push (VAPID; en Chrome se entrega vía FCM)
// ---------------------------------------------------------------------------
self.addEventListener("push", (event) => {
  let datos = { titulo: "Talachas", cuerpo: "Tienes una novedad.", url: "/" };
  try { datos = { ...datos, ...event.data.json() }; } catch { /* payload vacío */ }
  event.waitUntil(self.registration.showNotification(datos.titulo, {
    body: datos.cuerpo,
    icon: "icons/Icon-192.png",
    badge: "icons/badge-72.png",
    tag: datos.tag,
    data: { url: datos.url },
    vibrate: [80, 40, 120],
  }));
});

self.addEventListener("notificationclick", (event) => {
  event.notification.close();
  const destino = new URL(event.notification.data?.url ?? "/", self.location.origin).href;
  event.waitUntil((async () => {
    const ventanas = await self.clients.matchAll({ type: "window", includeUncontrolled: true });
    const abierta = ventanas.find((w) => w.url === destino);
    if (abierta) return abierta.focus();
    return self.clients.openWindow(destino);
  })());
});

// ---------------------------------------------------------------------------
// Mensajes desde la página
// ---------------------------------------------------------------------------
self.addEventListener("message", (event) => {
  const tipo = event.data?.tipo;
  if (tipo === "SKIP_WAITING") self.skipWaiting();
  if (tipo === "LOGOUT") event.waitUntil(caches.delete(C.api));
  if (tipo === "FLUSH_OUTBOX") event.waitUntil(vaciarOutbox().catch(() => {}));
});
