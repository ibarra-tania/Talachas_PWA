import 'dart:typed_data';

/// Contrato del puente web, común a la implementación JS y al stub móvil.
abstract interface class PuenteWeb {
  /// `true` si el navegador soporta Background Sync API.
  bool get soportaBackgroundSync;

  /// Guarda [operacion] (JSON) en la bandeja `outbox` de IndexedDB y registra
  /// un `sync` para que el Service Worker la reenvíe al volver la conexión,
  /// aunque la pestaña ya esté cerrada.
  Future<void> encolarConfirmacion(Map<String, Object?> operacion);

  /// Comparte el JWT vigente con el Service Worker (o `null` al cerrar sesión,
  /// lo que también purga la caché de API).
  Future<void> publicarSesion(String? accessToken);

  /// Estado actual del permiso de notificaciones Web Push.
  EstadoPermisoPush get estadoPermisoPush;

  /// Suscribe el navegador a Web Push con la llave pública VAPID.
  /// Devuelve `{endpoint, p256dh, auth}` o `null` si el usuario lo rechaza.
  Future<Map<String, String>?> suscribirPush(String vapidPublicKey);

  /// Cancela la suscripción Web Push del navegador y devuelve el `endpoint`
  /// cancelado (o `null` si no había suscripción).
  Future<String?> desuscribirPush();

  /// Registra [alHaberActualizacion] para avisar cuando un nuevo Service Worker
  /// queda listo para activar.
  void escucharActualizacionSw(void Function() alHaberActualizacion);

  /// Solicita al Service Worker en espera activar la nueva versión.
  Future<void> aplicarActualizacionSw();

  /// Si la PWA se puede instalar desde este navegador y cómo.
  EstadoInstalacion get estadoInstalacion;

  /// Abre el diálogo nativo de instalación. `true` si el usuario aceptó.
  Future<bool> instalarApp();

  /// Llama a [alCambiar] cuando cambia [estadoInstalacion].
  void escucharInstalacion(void Function() alCambiar);

  /// Dispositivo del visitante (para ofrecer APK, PWA o el QR de escritorio).
  PlataformaVisitante get plataforma;

  /// Abre el selector de archivos y devuelve la foto recortada en cuadrado,
  /// reducida a [maxLado] px y comprimida (WebP o JPEG). `null` si se canceló.
  /// Lanza [FormatException] si el navegador no puede leer el formato.
  Future<ImagenElegida?> elegirImagen({int maxLado = 512, double calidad = 0.85});
}

/// Foto ya comprimida, lista para Storage.
class ImagenElegida {
  /// Crea la imagen.
  const ImagenElegida(this.datos, this.tipo);

  /// Bytes codificados.
  final Uint8List datos;

  /// Tipo MIME (`image/webp` o `image/jpeg`).
  final String tipo;
}

/// Dispositivo desde el que se abrió la web.
enum PlataformaVisitante {
  /// Android: APK directo o PWA.
  android,

  /// iPhone / iPad: PWA desde Safari.
  ios,

  /// Otro móvil.
  movil,

  /// Computadora: QR para pasar al teléfono.
  escritorio;

  /// Convierte el texto de `talachas.instalar.plataforma()`.
  static PlataformaVisitante desdeJs(String? v) => values.firstWhere((p) => p.name == v, orElse: () => escritorio);
}

/// Cómo se puede instalar la PWA en el navegador actual.
enum EstadoInstalacion {
  /// Ya corre como app instalada (o no es web).
  instalada,

  /// El navegador ofrece su diálogo nativo (Chrome, Edge, Samsung Internet).
  disponible,

  /// Safari en iPhone/iPad: Compartir → Agregar a pantalla de inicio.
  ios,

  /// Móvil sin diálogo nativo: menú del navegador → Instalar app.
  manual,

  /// Navegador de escritorio sin soporte: no se ofrece.
  noSoportada;

  /// Convierte el texto de `talachas.instalar.estado()`.
  static EstadoInstalacion desdeJs(String? v) => switch (v) {
    'instalada' => instalada,
    'disponible' => disponible,
    'ios' => ios,
    'manual' => manual,
    _ => noSoportada,
  };
}

/// Estado del permiso de notificaciones en el navegador.
enum EstadoPermisoPush {
  /// El usuario concedió permiso.
  concedido,

  /// El usuario bloqueó las notificaciones en el sitio.
  denegado,

  /// Aún no se pregunta al usuario.
  pendiente,

  /// El navegador o plataforma no soporta Web Push.
  noSoportado;

  /// Convierte el valor devuelto por `talachas.push.status()`.
  static EstadoPermisoPush desdeJs(String? v) => switch (v) {
    'granted' => concedido,
    'denied' => denegado,
    'default' => pendiente,
    _ => noSoportado,
  };
}
