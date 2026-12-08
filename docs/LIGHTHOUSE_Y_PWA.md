# Lighthouse > 90 · PWA, Accesibilidad y Rendimiento

Guía de lo que ya se cambió en `web/`, por qué cada cambio cubre una auditoría concreta y cómo medirlo.

## 1. `web/manifest.json`

| Campo | Valor | Auditoría que cubre |
|---|---|---|
| `name`, `short_name` (≤ 12 caracteres) | "Talachas – Maestros…", "Talachas" | *Installable manifest* |
| `start_url` + `scope` + `id` | `/?source=pwa`, `/`, `/` | *Installable*; `id` estable evita instalaciones duplicadas |
| `display` + `display_override` | `standalone` (+ WCO / minimal-ui) | *Installable*, ventana de app en escritorio |
| `icons` 192 y 512 `any` | `icons/Icon-*.png` | *Installable* |
| `icons` 192 y 512 `maskable` | contenido dentro del 80 % central | *Manifest has a maskable icon* |
| `background_color` + `theme_color` + ícono 512 | `#12161C` | *Configured for a custom splash screen* |
| `<meta name="theme-color">` en `index.html` | `#12161C` | *Sets a theme color for the address bar* |
| `screenshots` `narrow` y `wide` | 540×1170, 1280×720 | Diálogo de instalación enriquecido de Chrome |
| `launch_handler` / `handle_links` | reusar la ventana abierta | Un enlace de WhatsApp no abre una segunda instancia |
| `shortcuts` | Buscar, Confirmar | Menú largo del ícono instalado |

Pendiente manual: sustituir `icons/screenshot-*.png` (marcadores) por capturas reales:

```bash
powershell -ExecutionPolicy Bypass -File tool/generar_iconos.ps1
```

## 2. `web/sw.js`

| Cambio | Para qué |
|---|---|
| La navegación sin red responde `index.html` con `ignoreSearch` (también para `/?source=pwa`) | *start_url responde 200 sin conexión* y cualquier `/m/<slug>` abre offline |
| `rpc/buscar_maestros` ahora se pide por **GET** (`rpc(..., get: true)`) y entra en Stale-While-Revalidate | El directorio funciona sin red con los últimos resultados |
| Cache-First para `fonts.gstatic.com` | Las fuentes de reserva de Flutter no se descargan dos veces |
| `sitemap.xml`, `robots.txt` y `/api/*` nunca se cachean | El SEO siempre ve datos frescos |
| Sin cambios: precache del App Shell versionado por `BUILD_ID`, Cache-First de CanvasKit, Network-First de la API, Background Sync y Push | — |

> **CSP:** Flutter Web descarga sus fuentes de reserva desde `fonts.gstatic.com`. La CSP anterior lo bloqueaba (texto con cuadros vacíos y un error en *Best Practices*). `deploy/vercel.json` ahora lo permite en `font-src` y `connect-src`.

## 3. `web/index.html`: App Shell

* La silueta del directorio (portada, buscador, chips, rejilla de tarjetas) se pinta en el primer frame solo con CSS en línea.
* **LCP:** Flutter dibuja en `<canvas>` y un canvas no es candidato a LCP, así que el LCP lo marca el `<h2>` del shell: menos de 1 s en 4G.
* **CLS ≈ 0:** el shell ocupa la misma geometría que el directorio de Flutter y tiene los mismos puntos de quiebre (600 px).
* `preconnect` / `dns-prefetch` a Supabase y `preload` de `flutter_bootstrap.js` con `fetchpriority="high"`.
* `js/arranque.js` retira el shell en el evento `flutter-first-frame` y registra el SW después de `load`.

## 4. Accesibilidad (Flutter Web)

* `main.dart` llama a `SemanticsBinding.instance.ensureSemantics()` en web. Sin esa llamada, Flutter solo crea el árbol accesible si el usuario pulsa *Enable accessibility*, y Lighthouse no ve botones ni encabezados.
* `Semantics(header: true)` en los títulos, `liveRegion` en avisos, banner de red y contador de resultados, y `semanticLabel` en imágenes.
* Contraste AA en toda la paleta; objetivos táctiles de 48 dp o más; "reducir movimiento" respetado en skeletons, Hero y transiciones.

## 5. Rendimiento

* `main.dart` ya no espera la sonda de red antes de `runApp`. Antes eran hasta 3 s de pantalla bloqueada sin señal.
* Imágenes con `cacheWidth` (decodificación al tamaño mostrado).
* Build con wasm (respaldo JS automático) y CanvasKit local.

## 6. Medir

```bash
flutter build web --release --wasm --no-web-resources-cdn --dart-define-from-file=.env
```
```bash
node tool/stamp_sw.mjs build/web
```
```bash
npx --yes serve -s build/web -l 8080
```
```bash
npx --yes @lhci/cli@0.13.2 autorun --config=lighthouserc.json
```

`@lhci/cli@0.13.2` usa Lighthouse 11, la última versión con la categoría **PWA**. Lighthouse 12 la eliminó, aunque sus auditorías de instalación siguen existiendo por separado. El `lighthouserc.json` mide con el preset *desktop*. Con el preset móvil (CPU ×4, 4G lento), el costo de iniciar el motor de Flutter (TBT) puede dejar *Performance* por debajo de 90 aunque LCP y CLS sean buenos. Hay que reportarlo con el preset usado.

## 7. Despliegue de lo nuevo

```bash
supabase db push
```
```bash
supabase functions deploy contactar-whatsapp solicitar-cotizacion
```
```bash
supabase secrets set IP_SALT=<cadena-aleatoria-de-64-hex>
```

En `web/robots.txt`, cambia el dominio del `Sitemap:` si no usas `talachas.vercel.app`.

### Plataforma (ML Kit, difuminado de rostros)

* Android: `minSdk 24`. Ya cumple el mínimo de ML Kit (21) y el modelo va empaquetado: no se descarga ni usa red.
* iOS: ML Kit exige iOS 15.5 o superior y no corre en simuladores arm64. Al generar `ios/`, pon `platform :ios, '15.5'` en el `Podfile`.

## 8. Resultados medidos (8 dic 2026, build release con wasm, servidor local)

| Auditoría | Herramienta | Escritorio | Móvil (CPU ×4) |
|---|---|---|---|
| **PWA** | Lighthouse 11.7 | **100** | — |
| **Accesibilidad** | Lighthouse 12.8 | **100** | **100** |
| **SEO** | Lighthouse 12.8 | **100** | **100** |
| **Rendimiento** | Lighthouse 12.8, aceleración real (`devtools`) | **90** | 64 |
| Prácticas recomendadas | Lighthouse 12.8 | 78* | 79* |
| LCP / CLS | — | 0.1–0.2 s / 0 | 0.9 s / 0 |

\* El backend local estaba apagado: los `ERR_CONNECTION_REFUSED` de la consola penalizan "Prácticas recomendadas". Contra un Supabase en línea esos errores desaparecen. Queda una advertencia del motor de Flutter (`IntlV8BreakIterator`) que no depende de este código.

**Cómo se llegó ahí:**

1. **App Shell.** El LCP real (`observedLargestContentfulPaint`) es de 125 ms en escritorio y 149 ms en móvil.
2. **Simulación de Lighthouse.** La simulación por defecto (Lantern) reportaba 8.5 s de LCP porque no sabe modelar un App Shell que Flutter reemplaza después. Por eso `lighthouserc.json` mide con aceleración real (`throttlingMethod: devtools`).
3. **wasm.** El build web dejó de fallar al actualizar `flutter_secure_storage` a 10.x, cuya versión anterior usaba `dart:html`. Con wasm, el TBT de escritorio bajó de 1,270 ms a 180 ms.
4. **Rutas del maestro fuera de la PWA.** La cámara, ML Kit, `image` y SQLite ya no entran en el bundle web.
5. **Probado y descartado: `COEP: credentialless`.** Con aislamiento entre orígenes, skwasm dibuja en otro hilo y el TBT móvil bajó a 6.1 s, pero la puntuación subió apenas 1 punto. Además, en un navegador integrado la pantalla quedó en blanco. Los clientes abren los perfiles desde el navegador interno de WhatsApp, así que no vale el riesgo.

**Límite honesto:** en móvil con CPU ×4, el arranque del motor de Flutter sigue bloqueando el hilo principal unos 9 s. Ninguna optimización del lado de la app lo baja de ahí. Por eso el criterio del CI es el preset de escritorio. Para un 90 en móvil haría falta servir el directorio como HTML estático y cargar Flutter solo al interactuar.

Para repetir la medición en local:
```bash
node tool/servir_web.mjs 8080 build/web
```
```bash
npx lighthouse@12.8.2 http://localhost:8080/ --preset=desktop --throttling-method=devtools --view
```