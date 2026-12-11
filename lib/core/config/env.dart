/// Configuración inyectada en tiempo de compilación.
///
/// Los valores llegan con `--dart-define-from-file=.env` (ver `.env.example`).
/// Ninguna llave privilegiada vive aquí: la `service_role` y la llave privada
/// VAPID existen solo en los secretos de Supabase y de GitHub.
library;

/// Variables de entorno de la aplicación (solo valores públicos).
abstract final class Env {
  /// URL del proyecto Supabase, p. ej. `https://xyz.supabase.co`.
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');

  /// Llave pública `anon`. Es segura de distribuir porque RLS protege los datos.
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
  );

  /// Origen público de la PWA; base de los enlaces de perfil y de QR.
  static const String publicBaseUrl = String.fromEnvironment(
    'PUBLIC_BASE_URL',
    defaultValue: 'https://talachas-drab.vercel.app',
  );

  /// DSN de Sentry (vacío = telemetría desactivada).
  static const String sentryDsn = String.fromEnvironment('SENTRY_DSN');

  /// Llave pública VAPID para suscribirse a Web Push.
  static const String vapidPublicKey = String.fromEnvironment(
    'VAPID_PUBLIC_KEY',
  );

  /// Enlace directo al instalador de Android (APK firmado, p. ej. un asset de
  /// GitHub Releases). Vacío = la web solo ofrece instalar la PWA.
  static const String apkUrl = String.fromEnvironment('APK_URL');

  /// `dev`, `staging` o `prod`.
  static const String appEnv = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'dev',
  );

  /// Precisión GPS máxima aceptada para sellar evidencia, en metros.
  static const int gpsPrecisionMaximaM = int.fromEnvironment(
    'GPS_MAX_ACCURACY_M',
    defaultValue: 50,
  );

  /// Falla rápido si falta configuración obligatoria.
  ///
  /// Lanza [StateError] para que un build mal configurado nunca llegue a producción.
  static void validar() {
    final faltantes = <String>[
      if (supabaseUrl.isEmpty) 'SUPABASE_URL',
      if (supabaseAnonKey.isEmpty) 'SUPABASE_ANON_KEY',
    ];
    if (faltantes.isNotEmpty) {
      throw StateError('Faltan variables de entorno: ${faltantes.join(', ')}');
    }
    if (!supabaseUrl.startsWith('https://') && appEnv == 'prod') {
      throw StateError('SUPABASE_URL debe usar HTTPS en producción');
    }
  }
}
