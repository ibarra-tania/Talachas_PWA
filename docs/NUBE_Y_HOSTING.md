# Servicios en la nube y cómo hospedar Talachas

## 1. Qué servicios usa y para qué

| Servicio | Qué hace en Talachas | Plan para el piloto |
|---|---|---|
| **Supabase** (PostgreSQL) | Base de datos con RLS en todas las tablas, vistas públicas, funciones (reputación, QR) y `pg_cron` | Gratis |
| Supabase **Auth** | Entrada del maestro con SMS (OTP) y del cliente con enlace al correo (PKCE) | Gratis |
| Supabase **Storage** | Bucket privado `evidencias` (URL firmadas de 1 h) y bucket público `avatares` | Gratis (1 GB) |
| Supabase **Realtime** | El maestro ve al instante que el cliente confirmó; el perfil público se actualiza solo | Gratis |
| Supabase **Edge Functions** (Deno) | `confirmar-servicio`, `eliminar-cuenta`, `contactar-whatsapp`, `solicitar-cotizacion` | Gratis |
| **Vercel** | Hospeda la PWA (CDN + HTTPS + HSTS) y las funciones `/api/og` (vista previa y SEO) y `/api/sitemap` | Hobby (académico) |
| **Twilio** | Envía los SMS del código de acceso (Supabase lo usa como proveedor) | ~0.18 USD por SMS |
| **Web Push (VAPID)** | Notificaciones a la PWA; Chrome entrega por FCM, Firefox y Safari por sus servicios | Gratis, sin cuenta |
| **Sentry** (opcional) | Errores de la app y la PWA, sin datos personales | Developer, gratis |
| **GitHub + Actions** | Repositorio y CI/CD: análisis, pruebas, pgTAP, Lighthouse y despliegue | Gratis |
| **Google Play Console** | Distribución Android (prueba interna con el AAB) | 25 USD una vez |
| **Apple TestFlight** (opcional) | Distribución iOS | 99 USD al año |
| **Google Fonts** | Fuentes de la PWA desde `fonts.gstatic.com` | Gratis |

ML Kit (detección de rostros) **no es un servicio en la nube**: el modelo va dentro de la app y nunca envía la foto.

## 2. Hospedaje paso a paso

### Paso 0. Herramientas en tu computadora

| Herramienta | Para qué |
|---|---|
| Flutter 3.35+ | Compilar la app y la PWA (ya está en `C:\Users\tass1\flutter`) |
| Node.js 20+ | Supabase CLI, Vercel CLI y los scripts de `tool/` |
| Git | Subir el código a GitHub |
| Docker Desktop | Solo para correr Supabase local y las pruebas pgTAP |

### Paso 1. Sube el código a GitHub
```bash
git init && git add . && git commit -m "Talachas: versión inicial"
```
```bash
git branch -M main && git remote add origin https://github.com/TU_USUARIO/talachas.git && git push -u origin main
```
`.gitignore` ya excluye `.env`, llaves y `build/`. Confirma con `git status` que `.env` no aparece.

### Paso 2. Crea el proyecto de Supabase
1. En supabase.com → *New project*. Elige la región **East US (North Virginia)**, la más cercana a México en el plan gratis. Guarda la contraseña de la base de datos.
2. En *Project Settings → API* copia **Project URL**, la llave **anon/publishable** (pública) y la **service_role** (secreta: solo para el servidor).
3. Pon la URL y la llave pública en tu `.env` (`SUPABASE_URL`, `SUPABASE_ANON_KEY`).

### Paso 3. Crea las tablas, políticas y funciones
```bash
npx supabase login
```
```bash
npx supabase link --project-ref TU_PROJECT_REF
```
```bash
npx supabase db push
```
Esto aplica las 7 migraciones de `supabase/migrations/`. Después abre *SQL Editor*, pega el contenido de `supabase/seed.sql` y ejecútalo: carga el aviso de privacidad vigente. Sin él nadie puede aceptar el aviso.

Comprueba en *Database → Extensions* que `pg_cron` esté activa; si no, actívala y vuelve a ejecutar la migración 5.

### Paso 4. Configura el inicio de sesión
1. *Authentication → Providers → Phone*: activa y elige **Twilio**. Necesitas una cuenta de Twilio con *Account SID*, *Auth Token* y *Messaging Service SID*. Para la demo puedes registrar **números de prueba** con un código fijo y no pagar SMS.
2. *Authentication → Providers → Email*: deja activo el enlace mágico (para clientes).
3. *Authentication → URL Configuration*: **Site URL** = tu dominio de Vercel; en **Redirect URLs** agrega `https://TU_DOMINIO/**`.

### Paso 5. Publica las Edge Functions
Genera las llaves de notificaciones y una sal para el límite anti-abuso:
```bash
npx web-push generate-vapid-keys
```
```bash
npx supabase secrets set PUBLIC_BASE_URL=https://TU_DOMINIO VAPID_SUBJECT=mailto:tu@correo.com VAPID_PUBLIC_KEY=... VAPID_PRIVATE_KEY=... IP_SALT=UNA_CADENA_LARGA_ALEATORIA
```
```bash
npx supabase functions deploy confirmar-servicio eliminar-cuenta contactar-whatsapp solicitar-cotizacion
```
`supabase/config.toml` ya marca `contactar-whatsapp` y `solicitar-cotizacion` como públicas (sin JWT). La llave pública VAPID también va en tu `.env` (`VAPID_PUBLIC_KEY`).

### Paso 6. Compila la PWA
```bash
flutter build web --release --wasm --no-web-resources-cdn --dart-define-from-file=.env
```
```bash
node tool/stamp_sw.mjs build/web
```
El segundo comando versiona el Service Worker y pone tu URL de Supabase en el `preconnect`.

### Paso 7. Publica en Vercel
1. Copia la PWA compilada a la carpeta de despliegue:
   ```bash
   robocopy build\web deploy\public /E
   ```
2. Inicia sesión y despliega:
   ```bash
   npx vercel login
   ```
   ```bash
   npx vercel deploy deploy --prod
   ```
   La primera vez pregunta el nombre del proyecto. Acepta la carpeta `deploy`: `deploy/vercel.json` ya trae cabeceras de seguridad, CSP, reescrituras de la SPA y las rutas para bots.
3. En el panel de Vercel → *Settings → Environment Variables* agrega `SUPABASE_URL`, `SUPABASE_ANON_KEY` y `PUBLIC_BASE_URL`, que usan `/api/og` y `/api/sitemap`. Vuelve a desplegar.

### Paso 8. Ajusta el dominio
1. Vercel → *Settings → Domains*: usa `tu-proyecto.vercel.app` o conecta tu dominio.
2. Actualiza el mismo valor en: `.env` (`PUBLIC_BASE_URL`), el secreto `PUBLIC_BASE_URL` de Supabase, *Site URL* de Auth y la línea `Sitemap:` de `web/robots.txt`. Recompila (pasos 6 y 7).

### Paso 9. Genera la app Android
```bash
keytool -genkey -v -keystore android/app/upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```
Crea `android/key.properties` con `storePassword`, `keyPassword`, `keyAlias=upload` y `storeFile=upload-keystore.jks`. Luego:
```bash
flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/symbols --dart-define-from-file=.env
```
```bash
flutter build appbundle --release --obfuscate --split-debug-info=build/symbols --dart-define-from-file=.env
```
- **Piloto:** comparte `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk` por enlace o QR.
- **Play Store:** sube el `.aab` a *Play Console → Pruebas internas*.

### Paso 10. Automatiza (opcional, recomendado)
En GitHub → *Settings → Secrets and variables → Actions* agrega:

| Secreto | Valor |
|---|---|
| `SUPABASE_URL`, `SUPABASE_ANON_KEY` | Del paso 2 |
| `SUPABASE_ACCESS_TOKEN`, `SUPABASE_DB_PASSWORD` | Token de supabase.com/dashboard/account/tokens y la contraseña de la BD |
| `VERCEL_TOKEN`, `VERCEL_ORG_ID`, `VERCEL_PROJECT_ID` | Del panel de Vercel (`.vercel/project.json` tras el primer deploy) |
| `ANDROID_KEYSTORE_B64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_PASSWORD` | El keystore en base64 y sus contraseñas |
| `SENTRY_DSN` (opcional) | De Sentry |

Variables: `PUBLIC_BASE_URL`, `VAPID_PUBLIC_KEY`, `SUPABASE_PROJECT_REF`. Desde ahí, cada `push` a `main` analiza, prueba, compila y despliega (`.github/workflows/ci.yml`).

### Paso 11. Verifica antes de presentar
1. Abre la URL en el celular, instálala ("Agregar a pantalla de inicio") y prueba el modo avión: el directorio y los perfiles ya vistos deben abrir.
2. Corre Lighthouse (ver `docs/LIGHTHOUSE_Y_PWA.md`).
3. Corre la prueba de usuario malintencionado contra producción y guarda la salida para el cartel:
   ```bash
   node tool/prueba_usuario_malintencionado.mjs
   ```
4. Con Docker encendido, corre las pruebas de base de datos:
   ```bash
   npx supabase start && npx supabase db reset && npx supabase test db
   ```
