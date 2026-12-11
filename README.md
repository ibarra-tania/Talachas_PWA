# Talachas – Pasaporte digital de oficios

Plataforma para que maestros de oficio (albañiles, plomeros, electricistas…) construyan un historial profesional **verificable**: fotos tomadas solo con la cámara de la app, selladas con hora del servidor y ubicación; confirmación del cliente por **QR/OTP de un solo uso**; y **avales** entre maestros.

Una sola base de código **Dart/Flutter**:

- **App nativa (Android/iOS)** para el trabajador: offline-first con SQLite, cámara, GPS, biometría y sincronización en segundo plano.
- **PWA (Flutter Web)** para clientes y empresas: perfil compartible por WhatsApp, App Shell, Service Worker con estrategias de caché, IndexedDB, Background Sync y Web Push.
- **Supabase**: PostgreSQL con RLS en todas las tablas, Storage con URL firmadas, Realtime y Edge Functions.

📐 Arquitectura completa, mapa Criterio → Código y comandos Release: [ARCHITECTURE.md](ARCHITECTURE.md)
📐 Arquitectura detallada y diagramas Mermaid: [docs/ARQUITECTURA.md](docs/ARQUITECTURA.md)
📜 Contratos de API (OpenAPI 3.1): [docs/openapi.yaml](docs/openapi.yaml)
🧪 Pruebas, permisos nativos y despliegue: [docs/PRUEBAS_Y_DESPLIEGUE.md](docs/PRUEBAS_Y_DESPLIEGUE.md)
🎨 Sistema de diseño ("libreta de obra con sello"): [docs/DISENO.md](docs/DISENO.md)
☁️ Servicios en la nube y hospedaje paso a paso: [docs/NUBE_Y_HOSTING.md](docs/NUBE_Y_HOSTING.md)
📈 Lighthouse, manifest y Service Worker (con resultados medidos): [docs/LIGHTHOUSE_Y_PWA.md](docs/LIGHTHOUSE_Y_PWA.md)

## Estructura

```
├── lib/
│   ├── app/                 # MaterialApp, go_router, SesionNotifier
│   ├── core/                # config, DI, errores, red, seguridad, tema, UI, puente web
│   └── features/            # auth · privacidad · trabajos · evidencia · confirmacion · perfil_publico
│       └── <feature>/{domain,data,presentation}
├── web/                     # index.html (App Shell), manifest.json, sw.js, js/, íconos
├── supabase/
│   ├── migrations/          # esquema, funciones/RPC, vistas públicas, RLS, Storage/Realtime
│   ├── functions/           # Edge Functions (Deno): confirmar-servicio, eliminar-cuenta
│   ├── tests/database/      # pgTAP (usuario malintencionado)
│   └── seed/                # Faker.js: 10 000 trabajadores, 50 000 trabajos
├── test/ · integration_test/
├── deploy/                  # vercel.json (cabeceras, CSP, rewrites) + /api/og (vista previa WhatsApp)
├── tool/                    # stamp_sw.mjs, generar_iconos.ps1, prueba_usuario_malintencionado.mjs
└── .github/workflows/ci.yml
```

## Puesta en marcha

Requisitos: Flutter ≥ 3.35, Supabase CLI, Node 20.

1. Genera las carpetas de plataforma y aplica los permisos de [PRUEBAS_Y_DESPLIEGUE.md §2](docs/PRUEBAS_Y_DESPLIEGUE.md):
   ```bash
   flutter create . --platforms=android,ios,web --org mx.talachas
   ```
   (Conserva los archivos de `web/` de este repositorio si `flutter create` pregunta.)
2. Dependencias y código generado (DTO con `freezed`/`json_serializable`):
   ```bash
   flutter pub get && dart run build_runner build --delete-conflicting-outputs
   ```
3. Backend local con migraciones, semilla y pruebas RLS:
   ```bash
   supabase start && supabase db reset && supabase test db
   ```
4. Configura el cliente:
   ```bash
   cp .env.example .env
   ```
5. Ejecuta la app nativa:
   ```bash
   flutter run --dart-define-from-file=.env
   ```
6. Ejecuta la PWA:
   ```bash
   flutter run -d chrome --web-port 8080 --dart-define-from-file=.env
   ```
7. Compila los artefactos Release:
   ```bash
   flutter build web --release --wasm --no-web-resources-cdn --dart-define-from-file=.env && node tool/stamp_sw.mjs build/web
   flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/symbols --dart-define-from-file=.env
   ```

## Cumplimiento de la rúbrica (resumen)

| Criterio | Dónde |
|---|---|
| 1.1 Planificación, metodología y versionamiento | GitFlow con ramas `feature/HU-xx`, CI obligatorio, [ARQUITECTURA.md](docs/ARQUITECTURA.md) |
| 1.2 App Shell, UI/UX y responsividad | `web/index.html`, `core/theme`, `breakpoints.dart`, skeletons, hápticos, transiciones |
| 2.1 Service Worker, Manifest y PWA | `web/sw.js` (Cache-First · SWR · Network-First), `web/manifest.json`, íconos maskable |
| 2.2 Sincronización, IndexedDB y notificaciones | `web/js/outbox.js` + Background Sync, Hive CE (IndexedDB), Web Push VAPID |
| 3.1 Servicios cloud y APIs | `supabase_flutter`, RPC, Realtime, Edge Functions, OpenAPI |
| 3.2 Seguridad móvil, permisos y hardware | cámara sin galería, GPS antifraude, `local_auth`, JWT en Keystore/Keychain |
| 4.1 Pruebas y Lighthouse | unitarias, `bloc_test`, SQLite real, `integration_test`, pgTAP, Lighthouse CI |
| 4.2 Despliegue | Vercel (HTTPS, CSP, HSTS), Supabase CLI, AAB/APK firmados |

## Historias de usuario cubiertas

HU-01 OTP por SMS (teléfono nunca público) · HU-02 aviso dinámico + consentimiento granular (exigido por RLS) · HU-03 fotos solo de cámara, hora del servidor, < 500 KB · HU-04 offline con cola idempotente · HU-05 QR de un uso, 48 h, Realtime · HU-06 `resena_con_confirmacion` · HU-07 perfil compartible con vista previa Open Graph · HU-08 avales (≥ 5 verificados, 3/mes, insignia al 3.º) · HU-09 búsqueda por oficio/colonia · HU-10 dHash de fotos reutilizadas · HU-11 rol empresa limitado a su organización · HU-12 eliminación total de la cuenta.

## Pendiente fuera del código

- **Rostros:** se difuminan en el teléfono con ML Kit + `ImageFilter.blur` antes de comprimir y subir (`lib/features/evidencia/`). **Placas** de vehículos: aún no; ML Kit no trae un detector de placas.
- Reemplazar `web/icons/screenshot-*.png` por capturas reales para el diálogo de instalación.
- Lighthouse, manifest y Service Worker: ver [docs/LIGHTHOUSE_Y_PWA.md](docs/LIGHTHOUSE_Y_PWA.md).
