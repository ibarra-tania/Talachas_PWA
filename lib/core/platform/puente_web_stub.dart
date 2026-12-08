import 'puente_web_contrato.dart';

export 'puente_web_contrato.dart';

/// Implementación vacía para Android/iOS.
PuenteWeb crearPuenteWeb() => const _PuenteNulo();

class _PuenteNulo implements PuenteWeb {
  const _PuenteNulo();

  @override
  bool get soportaBackgroundSync => false;

  @override
  Future<void> encolarConfirmacion(Map<String, Object?> operacion) async {}

  @override
  Future<void> publicarSesion(String? accessToken) async {}

  @override
  Future<Map<String, String>?> suscribirPush(String vapidPublicKey) async => null;
}
