# Arquitectura de Talachas

> Pasaporte digital de oficios · Flutter (Android, iOS y PWA) + Supabase.
> Este documento justifica cada decisión técnica y la liga con la rúbrica.

## 1. Decisión de stack

La especificación original (docx, sección 8) proponía React Native + Next.js.
Por directiva del proyecto, **todo se implementa en Dart/Flutter con una sola base de código** para la app nativa y la PWA. La equivalencia de herramientas es:

| Especificación original | Implementación Flutter | Motivo |
|---|---|---|
| React Native + Expo + SQLite | Flutter + `sqflite` | Mismo modelo offline, compilación AOT nativa |
| Next.js en Vercel | Flutter Web (wasm + JS) en Vercel | Comparte entidades, casos de uso y repositorios con la app |
| Monorepo TS + TanStack Query | Un paquete Dart con Clean Architecture | Los modelos y la lógica se comparten sin duplicar |
| Vitest | `flutter_test` + `mocktail` + `bloc_test` | Umbral de cobertura 80 % en CI |
| Playwright | `integration_test` (+ Lighthouse CI) | Flujos críticos en dispositivo real |
| pgTAP, Faker.js, Sentry, GitHub Actions | Se conservan | Independientes del framework |

## 2. Vista general

```mermaid
flowchart LR
  subgraph Dispositivo["📱 App nativa Flutter (trabajador)"]
    UI1[Presentation<br/>BLoC / Cubit]
    DOM1[Domain<br/>casos de uso]
    SQL[(SQLite<br/>trabajos_local · fotos_local · sync_queue)]
    HW[Cámara · GPS · Biometría]
    WM[WorkManager<br/>sync en 2º plano]
    SEC[(Keystore / Keychain<br/>JWT cifrado)]
  end

  subgraph Navegador["🌐 PWA Flutter Web (cliente / empresa)"]
    UI2[Presentation]
    IDB[(IndexedDB<br/>perfiles · outbox)]
    SW[Service Worker<br/>Cache-First · SWR · Network-First<br/>Background Sync · Push]
  end

  subgraph Supabase["☁️ Supabase"]
    AUTH[Auth<br/>OTP SMS · enlace mágico · PKCE]
    REST[PostgREST]
    PG[(PostgreSQL<br/>RLS en todas las tablas<br/>vistas públicas)]
    ST[(Storage<br/>evidencias privado · URL firmadas)]
    RT[Realtime<br/>postgres_changes · broadcast]
    EF[Edge Functions<br/>confirmar-servicio · eliminar-cuenta]
  end

  VER[Vercel<br/>estáticos + /api/og]
  SEN[Sentry<br/>sin datos personales]
  PUSH[Servicio Push<br/>FCM / Mozilla / Apple]

  UI1 --> DOM1 --> SQL
  HW --> UI1
  WM --> SQL
  SQL -- "TLS 1.3 · upsert idempotente" --> REST
  SQL -- "TLS · upload upsert" --> ST
  UI1 <-- "WSS" --> RT
  UI2 --> IDB
  SW --> IDB
  UI2 -- HTTPS --> REST
  SW -- "sync → POST" --> EF
  UI2 <-- WSS --> RT
  REST --> PG
  EF --> PG
  EF --> PUSH --> SW
  PG -. cifrado en reposo .- ST
  VER --> Navegador
  Dispositivo -. errores filtrados .-> SEN
  Navegador -. errores filtrados .-> SEN
  AUTH --- PG
```

**Puntos de cifrado:** TLS en todo tránsito (HTTPS/WSS, HSTS preload en Vercel), AES-256 en reposo (PostgreSQL y Storage de Supabase), JWT cifrado en Keystore/Keychain (`AlmacenSesionSeguro`), fotos sin EXIF y servidas solo con URL firmadas de 1 h.

## 3. Capas (Clean Architecture, feature-first)

```mermaid
flowchart TB
  subgraph presentation
    P1[Pages / Widgets] --> P2[BLoC · Cubit]
  end
  subgraph domain["domain (Dart puro, sin Flutter ni Supabase)"]
    D1[Casos de uso] --> D2[Repositorios abstractos]
    D1 --> D3[Entidades · Result · Failure]
  end
  subgraph data
    R1[Repositorios impl] --> DS1[LocalDatabaseService · PerfilCache]
    R1 --> DS2[RemoteDataSources]
    R1 --> M[DTO freezed / json_serializable]
  end
  P2 --> D1
  R1 -. implementa .-> D2
  DS2 --> SB[(Supabase)]
  DS1 --> LOC[(SQLite / IndexedDB)]
```

```
lib/
├── app/                     # MaterialApp, router (go_router), ShellNavegacion, SesionNotifier
├── core/                    # config, DI (get_it), errores tipados, red, seguridad, tema, UI base
└── features/
    ├── auth/                # OTP SMS (trabajador), correo/contraseña, enlace mágico, biometría
    ├── confirmacion/        # QR/OTP antifraude, Realtime, escáner, reseñas
    ├── contacto/            # Contacto WhatsApp privado y bandeja de cotizaciones
    ├── cuenta/              # Perfil web, direcciones, tema y suscripciones Web Push
    ├── descarga/            # Diálogo de instalación PWA / APK / QR
    ├── evidencia/           # cámara sin galería, GPS antifraude, difuminado ML Kit, dHash
    ├── inicio/              # panel Inicio: métricas responsivas, siguiente paso, guía
    ├── landing/             # portada web responsiva y buscador en frase
    ├── perfil/              # panel Perfil: perfil propio (editar), enlace público, cuenta
    ├── perfil_publico/      # PWA: directorio y perfil público SWR, caché IndexedDB
    ├── privacidad/          # aviso dinámico y consentimiento granular
    └── trabajos/            # motor offline-first: SQLite, cola, SyncBloc, WorkManager; lista y detalle
```

**Regla de dependencias:** `presentation → domain ← data`. `domain` no importa Flutter ni Supabase, por eso sus pruebas corren en milisegundos y la cobertura supera el 80 %.

## 4. Patrones y su justificación

| Patrón | Dónde | Por qué |
|---|---|---|
| **Repository** | `TrabajoRepository`, `PerfilRepository`, `ConfirmacionRepository` | La UI no sabe si los datos vienen de SQLite, IndexedDB o Supabase; permite mockear en pruebas y cambiar backend sin tocar casos de uso. |
| **Offline-Sync Queue (Outbox)** | `sync_queue` + `SyncQueueRepositoryImpl` | En obra no hay señal (HU-04). Escribir local + encolar en la **misma transacción** garantiza que nada se pierda; la cola entrega "al menos una vez". |
| **Idempotencia por llave del cliente** | UUID v4 generado en el dispositivo; `upsert … ignoreDuplicates`; Storage `upsert: true` | Reintentar nunca duplica (criterio "sin duplicados"). Probado en pgTAP (#6) y en `integration_test`. |
| **Arrendamiento (lease) por fila** | `reclamarListos()` | UI y WorkManager corren en isolates distintos; el `UPDATE … WHERE arrendado_hasta < ahora` es atómico en SQLite. |
| **Backoff exponencial con jitter** | `calcularBackoff()` | Evita tormentas de reintentos cuando muchos teléfonos recuperan señal a la vez y protege la batería. |
| **Result/Failure sellados** | `core/error` | Errores explícitos y exhaustivos en `switch`; ninguna excepción de terceros llega a la UI. |
| **BLoC/Cubit** | `SyncBloc`, `CapturaCubit`, `QrConfirmacionCubit`… | Estado inmutable, testeable con `bloc_test`; `droppable()` evita sincronizaciones concurrentes. |
| **App Shell** | `web/index.html` | HTML/CSS mínimo pintado antes de que Flutter arranque: FCP inmediato y percepción de carga < 1 s. |
| **Service Worker por estrategias** | `web/sw.js` | Cada recurso tiene la estrategia que su volatilidad pide (ver §6). |
| **Stale-While-Revalidate (doble)** | SW + `PerfilRepositoryImpl` | Perfil visible al instante desde caché y actualizado en segundo plano; funciona offline. |
| **Vistas como contrato público** | `perfil_publico_view` y afines | El público nunca toca tablas; columnas sensibles no existen en la superficie pública. |

## 5. Flujo offline-first (HU-03 / HU-04)

```mermaid
sequenceDiagram
  autonumber
  actor M as Maestro
  participant C as CapturaCubit
  participant P as ProcesadorEvidencia (isolate)
  participant L as SQLite
  participant B as SyncBloc / WorkManager
  participant S as Supabase

  M->>C: Disparar (etapa "después")
  par Foto y sello en paralelo
    C->>C: CameraController.takePicture()
    C->>C: Geolocator (precisión ≤ 50 m, sin mock)
  end
  C->>P: JPEG original + marca de agua
  P-->>C: ≤ 500 KB, sin EXIF, SHA-256, dHash
  M->>C: Guardar
  C->>L: TX { trabajos_local + fotos_local + sync_queue }
  Note over L: Sin señal: queda en cola
  B-->>B: connectivity_plus + sonda /auth/v1/health → en línea
  B->>L: reclamarListos (lease 2 min)
  loop cada foto no subida
    B->>S: Storage upload (upsert)
    B->>L: marcarFotoSubida
  end
  B->>S: upsert trabajos (ON CONFLICT DO NOTHING)
  B->>S: upsert fotos_trabajo
  S-->>S: triggers: hora del servidor + dHash vs. otras fotos
  B->>L: completar → estado_sync = sincronizado
  B->>L: borrar JPEG locales (libera espacio)
```

### 5.1 Navegación nativa y visualización de la evidencia

La app nativa usa `StatefulShellRoute.indexedStack` con tres paneles (**Inicio**, **Trabajos**, **Perfil**); cada uno conserva su historial al cambiar de pestaña. Detalle (`/trabajo/:id`), QR (`/trabajo/:id/qr`), captura, edición de perfil y privacidad se abren a pantalla completa sobre el shell. El banner de conectividad vive en el shell, visible en los tres paneles.

Como la cola borra los JPEG tras subirlos, `TrabajoRepository.fuentesFotos()` resuelve cada foto como **archivo local** (si sigue en el teléfono) o **URL firmada** de 1 h del bucket privado `evidencias` (política `evidencias_dueno_lee`); las firmas se reutilizan 50 min para que la caché de imágenes acierte.

Un trabajo solo es público cuando el cliente lo confirma. `refrescarEstados()` consulta `trabajos.estado` de los ya subidos y actualiza SQLite; se ejecuta al abrir la app, tras cada sincronización, al recibir la confirmación por Realtime en la pantalla del QR y al deslizar para actualizar. `EstadoVisual` traduce `EstadoSync × EstadoTrabajo` a las cuatro etapas que ve el maestro: capturada → subida → confirmada → pública.

## 6. Estrategias del Service Worker

```mermaid
flowchart TD
  R[fetch] --> G{¿GET?}
  G -- no --> NET[Red directa]
  G -- sí --> N{¿navegación?}
  N -- sí --> NF1[Network-First 3 s → index.html en caché → offline.html]
  N -- no --> H{host}
  H -- "*.supabase.co" --> A{ruta}
  A -- "/auth, /functions, /realtime" --> NET
  A -- "/storage/v1/object/sign|public" --> CF1[Cache-First · clave sin token · LRU 200]
  A -- "vistas públicas · rpc/buscar_maestros" --> SWR[Stale-While-Revalidate]
  A -- "/rest/v1 resto" --> NF2[Network-First 3 s + caché · se purga en logout]
  H -- mismo origen --> CF2[Cache-First · precache versionado por BUILD_ID]
```

## 7. Confirmación antifraude por QR (HU-05 / HU-06)

```mermaid
sequenceDiagram
  autonumber
  actor M as Maestro (app)
  actor Cl as Cliente (PWA)
  participant DB as PostgreSQL
  participant EF as Edge Fn confirmar-servicio
  participant RT as Realtime

  M->>DB: rpc generar_qr_confirmacion(trabajo)
  DB-->>M: token 128 bits + OTP 6 dígitos (solo se guardan hashes) · vence 48 h
  M->>RT: suscribirse confirmaciones_qr (RLS)
  Cl->>Cl: escanea https://…/confirmar/<token>
  Cl->>EF: POST {token} + JWT del cliente
  EF->>DB: rpc confirmar_servicio (con JWT → RLS)
  DB->>DB: FOR UPDATE · ¿expirado? ¿usado? ¿propio? ¿≥5 intentos?
  DB->>DB: usado_en = now() · trabajo → verificado
  DB-->>RT: postgres_changes + broadcast perfil:<slug>
  RT-->>M: ✅ "Trabajo verificado" (< 2 s, vibración)
  EF-->>Cl: 200 {estado: confirmado, trabajo_id}
  EF--)M: Web Push (sin bloquear la respuesta)
  Cl->>DB: insert resenas → policy resena_con_confirmacion
```

Sin señal en la PWA: la confirmación se guarda en IndexedDB (`outbox`) y el Service Worker la reenvía con **Background Sync** aunque la pestaña esté cerrada; la RPC responde `ya_confirmado` a reintentos del mismo cliente (idempotente).

## 8. Modelo de datos

```mermaid
erDiagram
  AUTH_USERS ||--|| PERFILES : "1:1 (teléfono solo aquí)"
  ORGANIZACIONES ||--o{ PERFILES : "rol empresa"
  ORGANIZACIONES ||--o{ EMPRESA_PROVEEDORES : ""
  PERFILES ||--o{ EMPRESA_PROVEEDORES : "proveedor"
  AVISO_PRIVACIDAD_VERSIONES ||--o{ CONSENTIMIENTOS : "versión aceptada"
  PERFILES ||--o{ CONSENTIMIENTOS : "append-only"
  PERFILES ||--o{ TRABAJOS : "trabajador"
  TRABAJOS ||--o{ FOTOS_TRABAJO : "evidencia"
  TRABAJOS ||--o| CONFIRMACIONES_QR : "un QR vigente"
  PERFILES ||--o{ CONFIRMACIONES_QR : "cliente"
  TRABAJOS ||--o| RESENAS : "una por trabajo"
  PERFILES ||--o{ AVALES : "avalador / avalado"
  PERFILES ||--o{ PUSH_SUSCRIPCIONES : ""

  TRABAJOS {
    uuid id PK "generado en el dispositivo"
    uuid trabajador_id FK
    float latitud "PRIVADO"
    float longitud "PRIVADO"
    timestamptz capturado_en "hora del dispositivo"
    timestamptz registrado_en "hora del servidor"
    estado_trabajo estado "solo vía RPC"
  }
  FOTOS_TRABAJO {
    uuid id PK
    text storage_path UK
    text sha256
    text phash_hex "dHash 64 bits"
    int tamano_bytes "<= 512000"
    timestamptz sellada_en "hora del servidor"
    estado_revision estado_revision
  }
  CONFIRMACIONES_QR {
    text token_hash UK "SHA-256"
    text otp_hash
    timestamptz expira_en "now + 48h"
    timestamptz usado_en "un solo uso"
    smallint intentos "max 5"
  }
```

## 9. Seguridad y ética por diseño (LFPDPPP 2025)

| Control | Implementación | Verificación |
|---|---|---|
| RLS en todas las tablas | `20261019000004_rls.sql` | pgTAP #1 |
| GRANT por columna (no se puede escribir `rol`, `estado`, sellos) | misma migración | pgTAP #7, script malicioso |
| Reseña solo con confirmación | política `resena_con_confirmacion` | pgTAP #15, #18 |
| Vistas públicas sin coordenadas ni teléfonos | `perfil_publico_view` y afines | pgTAP #2–3, `hasnt_column` |
| Consentimiento versionado, granular, append-only | `consentimientos` + trigger de hora del servidor | pgTAP #4, #22–23 |
| Aviso dinámico | `tiene_consentimiento_vigente()` exigido por RLS e `SesionNotifier` | router + RLS |
| Revocación inmediata | `fotos_publicas_view` + política de Storage | pgTAP #22 |
| Fotos solo de cámara | sin `image_picker`; `CameraController` | revisión de dependencias |
| Antifraude GPS | `isMocked`, antigüedad ≤ 2 min, precisión ≤ 50 m | `servicio_ubicacion.dart` |
| Fotos reutilizadas | dHash + Hamming ≤ 6 en trigger | prueba unitaria dHash |
| Tokens QR | 128 bits, solo hash en BD, 48 h, un uso, 5 intentos OTP | pgTAP #8, #16–19 |
| Sesión cifrada | `AlmacenSesionSeguro` (Keystore/Keychain) | — |
| Derecho de cancelación | `eliminar-cuenta` (Storage + cascade) | — |
| Sentry sin PII | `Telemetria.limpiar/depurar` | `nucleo_test.dart` |
| Cabeceras web | CSP estricta, HSTS, COOP, Permissions-Policy | Lighthouse Best Practices |

## 10. Matriz de trazabilidad con la rúbrica

| Criterio | Evidencia en el repositorio |
|---|---|
| 1.1 Planificación y versionamiento | GitFlow (`main` protegida, `feature/HU-xx`), CI obligatorio, `ARCHITECTURE.md` y este documento |
| 1.2 Arquitectura y UI/UX | App Shell (`web/index.html`), `core/theme`, `breakpoints.dart`, `ShellNavegacion` responsivo, skeletons, hápticos |
| 2.1 Service Worker, Manifest y PWA | `web/sw.js`, `web/manifest.json`, `tool/stamp_sw.mjs`, íconos maskable, aviso de actualización en `_ShellWeb` |
| 2.2 Sync, almacenamiento y notificaciones | `web/js/outbox.js` (IndexedDB + Background Sync), Hive CE, `sw.js` push, `SeccionAjustes` + `CuentaRepository` + Edge Function VAPID |
| 3.1 Cloud y APIs | `supabase_flutter`, RPC, Realtime, Edge Functions, `docs/openapi.yaml` |
| 3.2 Seguridad móvil y hardware | cámara, GPS, `local_auth`, `flutter_secure_storage`, permisos (ver PRUEBAS_Y_DESPLIEGUE.md) |
| 4.1 Pruebas y Lighthouse | `test/`, `integration_test/`, `supabase/tests`, `lighthouserc.json` |
| 4.2 Despliegue | `.github/workflows/ci.yml`, `deploy/vercel.json`, AAB/APK firmados |
