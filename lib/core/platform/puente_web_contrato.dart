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

  /// Suscribe el navegador a Web Push con la llave pública VAPID.
  /// Devuelve `{endpoint, p256dh, auth}` o `null` si el usuario lo rechaza.
  Future<Map<String, String>?> suscribirPush(String vapidPublicKey);
}
