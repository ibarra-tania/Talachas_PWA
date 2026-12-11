# ARCHITECTURE — Talachas

> **Pasaporte digital de oficios** · Arquitectura limpia en **Flutter / Dart** (Android, iOS y PWA Web) + **Supabase** + **Vercel**.

Este documento describe la arquitectura técnica real de **Talachas**, sus patrones de diseño (DMI), el flujo de datos de extremo a extremo, el ciclo de vida del **App Shell** y **Service Worker**, la estrategia de versionamiento Git, el plan de pruebas, el **Mapa Criterio → Código** contra la rúbrica de evaluación y los comandos exactos de compilación y despliegue.

---

## 1. Árbol de arquitectura del proyecto

```text
talachas/
├── .github/workflows/
│   ├── ci.yml                     # Calidad Flutter (≥ 80 % cobertura), pgTAP RLS, PWA + Lighthouse, Android AAB/APK, emulator test, deploy
│   ├── liberacion-pwa.yml         # Liberación por tag vX.Y.Z con verificación post-despliegue y rollback automático
│   └── monitoreo.yml              # Monitoreo periódico de producción
├── android/
│   └── app/
│       ├── build.gradle.kts       # minSdk 24, signingConfigs.release con key.properties
│       └── src/main/
│           ├── AndroidManifest.xml          # CAMERA, ACCESS_FINE/COARSE_LOCATION, USE_BIOMETRIC, POST_NOTIFICATIONS, sin READ_MEDIA_IMAGES
│           ├── kotlin/.../MainActivity.kt   # FlutterFragmentActivity (requerido por local_auth)
│           └── res/xml/network_security_config.xml # cleartextTrafficPermitted="false"
├── deploy/
│   ├── vercel.json                # Rewrites SPA + /api/og, HSTS, CSP estricta, Cache-Control por recurso
│   └── api/
│       ├── og.js                  # Open Graph dinámico para bots (WhatsApp/Facebook) en /m/<slug>
│       └── sitemap.js             # Sitemap dinámico desde vistas públicas
├── docs/                          # Documentación complementaria (ARQUITECTURA.md, DISENO.md, LIGHTHOUSE_Y_PWA.md, NUBE_Y_HOSTING.md, openapi.yaml)
├── integration_test/
│   └── flujo_offline_test.dart    # Flujo completo offline-first e idempotencia
├── lib/
│   ├── main.dart                  # Punto de entrada: usePathUrlStrategy, Env.validar, SemanticsBinding web, Telemetria, DI, WorkManager
│   ├── app/
│   │   ├── app.dart               # TalachasApp, _ShellMovil (SyncBloc + CandadoBiometrico), _ShellWeb (BannerConectividad + aviso SW)
│   │   ├── router.dart            # GoRouter declarativo con guardias de sesión/consentimiento y tree-shaking web (if (!kIsWeb))
│   │   ├── sesion_notifier.dart   # Escucha AuthRepository.cambiosDeToken, publica JWT al SW y verifica consentimiento vigente
│   │   └── shell_navegacion.dart  # Shell móvil/tablet/escritorio (NavigationBar < 600 dp · NavigationRail ≥ 600 dp)
│   ├── core/
│   │   ├── config/env.dart        # Variables públicas vía --dart-define-from-file=.env y Env.validar() fail-fast
│   │   ├── di/injector.dart       # GetIt: composición de dependencias compartidas y exclusivas móviles
│   │   ├── error/                 # Result<T> (Ok/Err), Failure sellado y mapearError()
│   │   ├── network/               # ServicioConectividad (connectivity_plus + sonda HTTP /auth/v1/health) y EstadoRed
│   │   ├── platform/              # PuenteWeb (js_interop/stub), archivos (io/stub), imagen_local (io/stub)
│   │   ├── security/              # AlmacenSesionSeguro, BovedaSesion, ServicioBiometrico, AccionCritica
│   │   ├── telemetry/             # Telemetria (Sentry con depuración de PII: teléfonos, correos, coordenadas)
│   │   ├── theme/                 # AppColors (ThemeExtension claro/oscuro WCAG AA), AppTheme, BreakpointsContext, Espacio/Radios/Duracion
│   │   ├── ui/                    # BannerConectividad, Avisos, Skeleton, SliverAdaptativo, EncabezadoWeb, PieWeb, Sello, Haptics
│   │   └── util/telefono.dart     # Normalización y validación E.164 México (+52)
│   └── features/
│       ├── auth/                  # OTP SMS (móvil), correo/contraseña/enlace mágico (web), CandadoBiometrico
│       ├── confirmacion/          # Generación de QR/OTP (48 h, 1 uso), Realtime, escáner MobileScanner, reseñas
│       ├── contacto/              # Contacto WhatsApp sin exponer teléfono, cotizaciones y bandeja del maestro
│       ├── cuenta/                # Gestión de cuenta web, direcciones, tema y suscripciones Web Push (push_suscripciones)
│       ├── descarga/              # Botón inteligente PWA / APK / QR escritorio
│       ├── evidencia/             # CameraController sin galería, Geolocator antifraude, ML Kit face blur, compresión ≤ 500 KB, dHash
│       ├── inicio/                # Tablero del maestro con métricas responsivas y siguiente paso sugerido
│       ├── landing/               # Portada web responsiva con buscador en frase
│       ├── perfil/                # Edición de perfil propio, completitud y enlace público
│       ├── perfil_publico/        # Directorio (SWR) y perfil público (/m/:slug) con caché Hive CE / IndexedDB
│       ├── privacidad/            # Aviso dinámico de privacidad y consentimiento granular LFPDPPP
│       └── trabajos/              # Motor offline-first: SQLite, sync_queue, SyncBloc, WorkManager, lista y detalle
├── supabase/
│   ├── migrations/                # Esquema, RPCs, vistas públicas, RLS en todas las tablas, Storage/Realtime, contacto y cuenta web
│   ├── functions/                 # Edge Functions Deno (confirmar-servicio, contactar-whatsapp, solicitar-cotizacion, eliminar-cuenta) + _shared/push.ts
│   └── tests/database/            # Pruebas pgTAP de seguridad RLS y contratos SQL
├── test/                          # Pruebas unitarias, bloc_test, SQLite FFI y pruebas de widgets responsivos/WCAG
├── tool/                          # stamp_sw.mjs, verificar_despliegue.mjs, servir_web.mjs, generar_iconos.ps1
├── web/
│   ├── index.html                 # App Shell estático con CSS crítico en línea (LCP < 1 s, CLS ≈ 0)
│   ├── offline.html               # Respaldo offline claro/oscuro sin JS en línea
│   ├── manifest.json              # Manifiesto instalable (maskable icons, shortcuts, screenshots, standalone)
│   ├── sw.js                      # Service Worker multi-estrategia + Background Sync + Web Push
│   ├── flutter_bootstrap.js       # Bootstrap CanvasKit local
│   └── js/                        # instalar.js, idb.js, outbox.js, arranque.js, imagen.js
├── ARCHITECTURE.md                # Este documento
├── lighthouserc.json              # Umbrales Lighthouse CI (≥ 90 en performance, accessibility, best-practices, pwa)
└── pubspec.yaml                   # Dependencias congeladas y configuración de Flutter
```

---

## 2. Capas, flujo de datos y patrones de diseño (DMI)

### 2.1 Clean Architecture + Feature-First

```text
presentation (Pages, Widgets, BLoC/Cubit)
        │
        ▼
domain (Entidades, Casos de Uso, Contratos Repository, Result/Failure — Dart puro)
        ▲
        │
data (RepositoryImpl, LocalDataSource SQLite/Hive, RemoteDataSource Supabase, DTOs Freezed)
```

- **Regla de dependencia estricta:** `domain` no importa `flutter` ni `supabase_flutter`. `presentation` invoca casos de uso o repositorios vía `GetIt` (`lib/core/di/injector.dart`) y observa estados inmutables con `flutter_bloc` (`SyncBloc`, `CapturaCubit`, `QrConfirmacionCubit`, `ConfirmarServicioCubit`, `DirectorioCubit`, `PerfilCubit`, `DireccionesCubit`).
- **Separación móvil vs. PWA en compilación:** En `lib/app/router.dart` y `lib/core/di/injector.dart`, las rutas y dependencias exclusivas del maestro (`/captura`, `/trabajo/:id`, `CameraController`, `google_mlkit_face_detection`, `sqflite`, `workmanager`) están protegidas bajo `if (!kIsWeb)`, permitiendo al compilador web eliminarlas por *tree-shaking*.

### 2.2 Patrones de diseño aplicados y su justificación

1. **Repository + DataSources duales:** `TrabajoRepositoryImpl`, `PerfilRepositoryImpl` y `ConfirmacionRepositoryImpl` abstraen el origen real (`SQLite`, `Hive CE / IndexedDB` o `Supabase`) de la capa de presentación.
2. **Offline-Sync Queue (Outbox transaccional):** `LocalDatabaseService.guardarTrabajoConEvidencia()` inserta `trabajos_local`, `fotos_local` y `sync_queue` en una única transacción atómica SQLite. En la web, `ConfirmacionRepositoryImpl._confirmar()` delega en `PuenteWeb.encolarConfirmacion()` (`web/js/outbox.js` → IndexedDB `talachas-pwa/outbox`).
3. **Arrendamiento atómico (Lease) y Backoff exponencial con jitter:** `LocalDatabaseService.reclamarListos()` evita colisiones entre el hilo de UI (`SyncBloc`) y el isolate de `WorkManager` (`segundo_plano_movil.dart`); `calcularBackoff()` espacia los reintentos tras fallos de red.
4. **Idempotencia por UUID v4 del cliente:** El dispositivo genera el UUID del trabajo y de cada foto; el servidor usa `upsert` sin duplicar filas y Storage usa `upsert: true`.
5. **Result / Failure sellados + `mapearError()`:** Toda falla de red, timeout, almacenamiento o RLS (`42501`, `PGRST301`, `413`, excepciones SQL de negocio) se convierte en `NetworkFailure`, `AuthFailure`, `PermissionFailure`, `ValidationFailure`, `CacheFailure` o `ServerFailure` sin filtrar detalles internos ni PII a la UI.
6. **Stale-While-Revalidate (SWR) doble:** El navegador sirve perfiles desde caché en `web/sw.js` mientras revalida en segundo plano, y `PerfilRepositoryImpl` entrega primero desde `PerfilCacheDataSource` (`Hive CE` / IndexedDB) antes de actualizar desde Supabase.
7. **Bóveda biométrica ligada a Keystore/Keychain:** `BovedaSesion` envuelve `FlutterSecureStorage` (`AlmacenSesionSeguro`) y retiene un JWT expirado (`accessToken()` devuelve `null`) hasta que `CandadoBiometrico` valida huella, Face ID o PIN del dispositivo mediante `ServicioBiometrico` (`local_auth`).

---

## 3. Flujo del App Shell, Service Worker, Offline Sync y Web Push

```mermaid
flowchart TD
  U["Navegador abre / o /m/slug"] --> SH["web/index.html: App Shell CSS crítico (LCP < 1 s, CLS ≈ 0)"]
  SH --> JS1["js/instalar.js captura beforeinstallprompt"]
  SH --> FB["flutter_bootstrap.js carga CanvasKit local + main.dart.wasm/js"]
  FB -- "evento flutter-first-frame" --> AR["js/arranque.js retira #shell y registra web/sw.js"]
  AR --> SW{"web/sw.js · fetch"}

  SW -- "Navegación HTML" --> NAV["Network-First (3 s) → index.html en caché → offline.html"]
  SW -- "App Shell / CanvasKit / Storage firmado" --> CF["Cache-First (BUILD_ID / LRU 200)"]
  SW -- "Vistas públicas / buscar_maestros" --> SWR["Stale-While-Revalidate (talachas-perfiles-v1)"]
  SW -- "REST /rest/v1/ privado" --> NF["Network-First (3 s) + talachas-api-v1 (purgada en LOGOUT)"]
  SW -- "/auth, /functions, /realtime, POST/PATCH/DELETE" --> NET["Red directa (nunca cacheada)"]

  OFF["Confirmación sin red en PWA"] --> IDB["IndexedDB (talachas-pwa: outbox + meta.jwt)"]
  IDB --> BS["Background Sync tag: talachas-outbox → POST /functions/v1/confirmar-servicio"]
  PUSH["Edge Fn confirmar-servicio → _shared/push.ts (VAPID)"] --> SWP["sw.js evento push → showNotification()"]
```

### Ciclo de actualización del Service Worker
1. Cuando se despliega una versión nueva, `tool/stamp_sw.mjs` recalcula `BUILD_ID` (hash SHA-256 del App Shell) y actualiza `build/web/sw.js` y `build/web/version.json`.
2. `web/js/arranque.js` detecta `updatefound` (`installed` con controlador previo) y notifica a `window.talachas.sw`.
3. `_ShellWeb` (`lib/app/app.dart`) escucha mediante `PuenteWeb.escucharActualizacionSw()` y muestra una barra discreta con el botón **Actualizar**, que dispara `SKIP_WAITING` y recarga la ventana limpiamente.

---

## 4. Estrategia Git y flujo de versionamiento

- **Modelo:** GitFlow simplificado / Feature-Branch sobre `main` protegida.
- **Ramas:**
  - `main`: rama estable de producción (despliegue continuo verificado por CI).
  - `feature/HU-xx-*`: ramas de trabajo por historia de usuario o módulo.
  - `fix/*` y `docs/*`: correcciones puntuales y documentación.
- **Etiquetas de liberación:** Tags semánticos `vX.Y.Z` (p. ej. `v1.0.0`), que disparan `.github/workflows/liberacion-pwa.yml` con empaquetado inmutable, verificación en producción (`tool/verificar_despliegue.mjs`) y rollback automático si falla una prueba de humo.
- **Reglas de calidad en CI (`.github/workflows/ci.yml`):**
  - `dart format --output=none --set-exit-if-changed lib test integration_test`
  - `flutter analyze --no-fatal-infos --fatal-warnings`
  - `flutter test --coverage` con umbral mínimo de **80 %** (excluyendo código generado y vistas).
  - `supabase test db` (pgTAP RLS) y `@lhci/cli` con umbral **≥ 90** en las 4 categorías de `lighthouserc.json`.

---

## 5. Mapa Criterio → Código (Guía de defensa en vivo)

| Criterio | Qué demostrar | Archivos, clases y métodos exactos |
|---|---|---|
| **1.1** Planificación, Git y arquitectura | Clean Architecture, decisiones DMI, diagrama App Shell/SW y flujo Git | `ARCHITECTURE.md`, `docs/ARQUITECTURA.md`, `.github/workflows/ci.yml`, `.github/workflows/liberacion-pwa.yml`, `lib/core/di/injector.dart` (`configurarDependencias`) |
| **1.2** App Shell y UI/UX responsiva | Primer pintado instantáneo sin pantalla blanca, sistema de diseño `ThemeExtension`, contraste AA, breakpoints `<600` / `600–1023` / `≥1024` | `web/index.html` (`#shell`, `.buscador`), `web/offline.html`, `lib/core/theme/app_colors.dart` (`AppColors`), `lib/core/theme/app_theme.dart` (`AppTheme`), `lib/core/theme/breakpoints.dart` (`ClaseTamano`), `lib/app/shell_navegacion.dart` (`ShellNavegacion`), `lib/core/ui/vista_adaptativa.dart` (`SliverAdaptativo`), `lib/core/ui/web/estructura_web.dart` (`EncabezadoWeb`, `PieWeb`), `lib/features/inicio/inicio_page.dart` (`_Metricas`) |
| **2.1** Service Worker, Manifest y PWA | Instalabilidad, iconos `any` y `maskable`, shortcuts, precache versionado y 3 estrategias de caché | `web/manifest.json`, `web/sw.js` (`cacheFirst`, `staleWhileRevalidate`, `networkFirst`, `navegacion`), `web/js/instalar.js`, `web/js/arranque.js` (`window.talachas.sw`), `tool/stamp_sw.mjs`, `deploy/vercel.json` |
| **2.2** Offline, IndexedDB, Background Sync y Push | Persistencia local móvil/web, cola transaccional/outbox, sincronización en segundo plano y Web Push VAPID | `lib/features/trabajos/data/datasources/local_database_service.dart` (`LocalDatabaseService.guardarTrabajoConEvidencia`, `reclamarListos`), `lib/features/trabajos/presentation/bloc/sync_bloc.dart` (`SyncBloc`), `lib/features/trabajos/data/background/segundo_plano_movil.dart` (`SincronizacionSegundoPlano`), `web/js/idb.js`, `web/js/outbox.js` (`talachas.outbox`, `talachas.push`), `web/sw.js` (`sync`, `push`, `notificationclick`), `lib/features/cuenta/data/cuenta_repository.dart` (`guardarSuscripcionPush`, `eliminarSuscripcionPush`), `lib/features/cuenta/presentation/secciones/seccion_ajustes.dart` (`_NotificacionesWeb`), `supabase/functions/_shared/push.ts` (`enviarPush`) |
| **3.1** Servicios Cloud, Auth y APIs | Supabase PKCE/OTP/JWT, Realtime, Edge Functions, estados async loading/empty/error y mapeo de fallos | `lib/features/auth/data/auth_repository_impl.dart` (`AuthRepositoryImpl`), `lib/app/sesion_notifier.dart` (`SesionNotifier`), `lib/core/error/mapeo_errores.dart` (`mapearError`), `lib/features/confirmacion/data/confirmacion_repository_impl.dart` (`observarConfirmacion`, `_confirmar`), `lib/features/contacto/cotizaciones_page.dart` (`CotizacionesPage`), `supabase/functions/` |
| **3.2** Seguridad móvil, permisos y hardware | Sin secretos en código (`--dart-define`), HTTPS estricto, Keystore/Keychain + biometría, cámara sin galería y GPS antifraude | `lib/core/config/env.dart` (`Env.validar`), `lib/core/security/almacen_sesion_seguro.dart`, `lib/core/security/boveda_sesion.dart` (`BovedaSesion`), `lib/core/security/servicio_biometrico.dart` (`ServicioBiometrico`), `lib/features/auth/presentation/candado_biometrico.dart` (`CandadoBiometrico`), `lib/features/evidencia/data/servicio_ubicacion.dart` (`ServicioUbicacion.asegurarPermiso`, `obtenerSello`), `lib/features/evidencia/presentation/cubit/captura_cubit.dart` (`CapturaCubit`), `lib/features/confirmacion/presentation/pages/confirmar_servicio_page.dart` (`_Escaner`), `android/app/src/main/AndroidManifest.xml`, `android/app/src/main/res/xml/network_security_config.xml` |
| **4.1** Pruebas y Lighthouse | Unitarias, `bloc_test`, SQLite FFI, widgets responsivos/contraste WCAG, integración, pgTAP y Lighthouse > 90 | `test/core/ui_responsiva_y_contraste_test.dart`, `test/core/boveda_sesion_test.dart`, `test/core/nucleo_test.dart`, `test/features/cuenta/push_suscripcion_test.dart`, `test/features/trabajos/*`, `integration_test/flujo_offline_test.dart`, `supabase/tests/database/*.test.sql`, `lighthouserc.json` |
| **4.2** Despliegue y entrega Release | Hosting HTTPS en Vercel con CSP/HSTS, verificación de despliegue y APK/AAB Release firmado | `deploy/vercel.json`, `.github/workflows/ci.yml`, `.github/workflows/liberacion-pwa.yml`, `android/app/build.gradle.kts` (`signingConfigs.release`), `tool/verificar_despliegue.mjs`, `docs/NUBE_Y_HOSTING.md` |

---

## 6. Plan de pruebas y comandos de compilación Release

### 6.1 Verificación local de calidad y pruebas

```bash
# 1. Dependencias y código generado
flutter pub get
dart run build_runner build --delete-conflicting-outputs

# 2. Formato y análisis estático estricto
dart format --output=none --set-exit-if-changed lib test integration_test
flutter analyze --no-fatal-infos --fatal-warnings

# 3. Suite de pruebas unitarias, SQLite real, BLoC y widgets responsivos/WCAG
flutter test --coverage --reporter expanded

# 4. Verificación sintáctica de scripts PWA
node --check web/sw.js
node --check web/js/arranque.js
node --check web/js/outbox.js
node --check web/js/idb.js
node --check web/js/instalar.js
```

### 6.2 Compilación Release (PWA Web y Android APK / App Bundle)

```bash
# PWA Web Release (WebAssembly + respaldo JS, CanvasKit local, Service Worker sellado)
flutter build web --release --wasm --no-web-resources-cdn --dart-define-from-file=.env
node tool/stamp_sw.mjs build/web

# Auditoría Lighthouse CI local (> 90 en Desktop)
npx --yes @lhci/cli@0.13.2 autorun --config=lighthouserc.json

# Android APK Release dividido por ABI (ofuscado)
flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/symbols --dart-define-from-file=.env

# Android App Bundle (AAB) para Google Play (requiere android/key.properties en release)
flutter build appbundle --release --obfuscate --split-debug-info=build/symbols --dart-define-from-file=.env
```
