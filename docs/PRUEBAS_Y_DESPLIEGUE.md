# Pruebas, permisos nativos y despliegue

## 1. Estrategia de pruebas

| Nivel | Herramienta | Archivos | Qué demuestra |
|---|---|---|---|
| Unitarias (dominio) | `flutter_test` + `mocktail` | `test/features/**/…_test.dart` | Reglas HU-03/04/05/06, validaciones, mapeo de errores |
| Estado | `bloc_test` | `sync_bloc_test.dart`, `confirmacion_test.dart` | Sync al recuperar red, celebración en tiempo real, reseña tras confirmar |
| Datos reales | `sqflite_common_ffi` (SQLite en memoria) | `local_database_service_test.dart` | Atomicidad, arrendamiento, backoff, estados |
| Imagen | `package:image` | `procesador_evidencia_test.dart` | ≤ 500 KB en el peor caso, sin EXIF, dHash robusto |
| Integración | `integration_test` (emulador) | `integration_test/flujo_offline_test.dart` | Sin señal → vuelve la red → < 30 s y **cero duplicados** |
| Seguridad BD | pgTAP (`supabase test db`) | `supabase/tests/database/01_rls_seguridad.test.sql` | 24 aserciones de RLS, vistas, QR y avales |
| Ataque real | Node | `tool/prueba_usuario_malintencionado.mjs` | 13 ataques con la llave pública contra la API desplegada |
| PWA | Lighthouse CI 0.13 (LH 11) | `lighthouserc.json` | ≥ 90 en PWA, Performance, Accesibilidad, Best Practices |

```bash
dart run build_runner build --delete-conflicting-outputs
```
```bash
flutter test --coverage
```
```bash
supabase start && supabase db reset && supabase test db
```
```bash
flutter test integration_test
```

**Cobertura:** el CI excluye código generado (`*.g.dart`, `*.freezed.dart`) y widgets de presentación pura, y falla por debajo de 80 % (`very_good_coverage`).

> Lighthouse 12 eliminó la categoría "PWA"; por eso el CI fija `@lhci/cli@0.13.2` (Lighthouse 11), que aún la puntúa, y además afirma `installable-manifest`, `service-worker` y `maskable-icon` de forma individual.

### Rendimiento de Flutter Web (Lighthouse ≥ 90)

1. **App Shell** en `index.html`: FCP sin esperar al motor.
2. `--wasm` (skwasm) con respaldo JS automático; CanvasKit servido localmente (`--no-web-resources-cdn`) y cacheado por el SW.
3. `preconnect` a Supabase y `preload` de `flutter_bootstrap.js`.
4. Imágenes con `cacheWidth` y URL firmadas cacheadas (Cache-First, LRU 200).
5. Accesibilidad: contraste AA en toda la paleta, `Semantics` en controles personalizados, regiones *live* para estado de red, objetivos táctiles ≥ 48 dp, respeto a "reducir movimiento".

## 2. Permisos nativos

Tras `flutter create . --platforms=android,ios,web --org mx.talachas` agrega:

### Android · `android/app/src/main/AndroidManifest.xml`

```xml
<uses-permission android:name="android.permission.INTERNET"/>
<uses-permission android:name="android.permission.ACCESS_NETWORK_STATE"/>
<uses-permission android:name="android.permission.CAMERA"/>
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
<uses-permission android:name="android.permission.USE_BIOMETRIC"/>
<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
<uses-feature android:name="android.hardware.camera" android:required="true"/>
<!-- Sin READ_MEDIA_IMAGES / READ_EXTERNAL_STORAGE: la galería no es accesible por diseño. -->

<application
    android:allowBackup="false"
    android:usesCleartextTraffic="false"
    android:networkSecurityConfig="@xml/network_security_config" ...>
```

`android/app/src/main/res/xml/network_security_config.xml`:

```xml
<network-security-config>
  <base-config cleartextTrafficPermitted="false">
    <trust-anchors><certificates src="system"/></trust-anchors>
  </base-config>
</network-security-config>
```

`MainActivity` debe extender `FlutterFragmentActivity` (requisito de `local_auth`). `minSdk 24`.

### iOS · `ios/Runner/Info.plist`

```xml
<key>NSCameraUsageDescription</key>
<string>Tomamos las fotos de tus trabajos en el momento para que tus clientes sepan que son reales.</string>
<key>NSLocationWhenInUseUsageDescription</key>
<string>Sellamos cada foto con la ubicación de la obra. Tu ubicación exacta nunca se publica.</string>
<key>NSFaceIDUsageDescription</key>
<string>Usa Face ID para abrir Talachas rápido y seguro.</string>
<key>BGTaskSchedulerPermittedIdentifiers</key>
<array><string>talachas.sync.periodica</string><string>talachas.sync.al_reconectar</string></array>
<key>UIBackgroundModes</key>
<array><string>fetch</string><string>processing</string></array>
```

No se declara `NSPhotoLibraryUsageDescription`: la app no puede leer la fototeca.

## 3. Despliegue

| Componente | Destino | Cómo |
|---|---|---|
| Base de datos | Supabase Cloud | `supabase db push` (migraciones versionadas) |
| Edge Functions | Supabase | `supabase functions deploy confirmar-servicio eliminar-cuenta` + `supabase secrets set --env-file supabase/functions/.env` |
| PWA | Vercel (HTTPS + HSTS) | `flutter build web --release --wasm --no-web-resources-cdn` → `node tool/stamp_sw.mjs` → `vercel deploy deploy --prod` |
| Android | APK por ABI (piloto) y AAB (Play) | `flutter build appbundle --release --obfuscate --split-debug-info=build/symbols` |
| iOS | TestFlight | `flutter build ipa --release --obfuscate --split-debug-info=build/symbols` |

Variables de Vercel (función `/api/og`): `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `PUBLIC_BASE_URL`.

### Antes de liberar

1. CI en verde (análisis, ≥ 80 % cobertura, pgTAP, Lighthouse ≥ 90).
2. Prueba de usuario malintencionado contra producción y archivar su salida para el cartel:
   ```bash
   node tool/prueba_usuario_malintencionado.mjs
   ```
3. Verificar en un Android real: captura sin señal → modo avión → reactivar → aparece "Sincronizando" y el trabajo pasa a "Falta confirmación" en < 30 s.
4. Escanear el QR desde otro teléfono y comprobar que el maestro ve "¡Trabajo verificado!" en < 2 s.
