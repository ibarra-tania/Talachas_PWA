import 'package:flutter/foundation.dart';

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
  EstadoPermisoPush get estadoPermisoPush => EstadoPermisoPush.noSoportado;

  @override
  Future<Map<String, String>?> suscribirPush(String vapidPublicKey) async => null;

  @override
  Future<String?> desuscribirPush() async => null;

  @override
  void escucharActualizacionSw(void Function() alHaberActualizacion) {}

  @override
  Future<void> aplicarActualizacionSw() async {}

  @override
  EstadoInstalacion get estadoInstalacion => EstadoInstalacion.instalada;

  @override
  Future<bool> instalarApp() async => false;

  @override
  void escucharInstalacion(void Function() alCambiar) {}

  @override
  PlataformaVisitante get plataforma =>
      defaultTargetPlatform == TargetPlatform.iOS ? PlataformaVisitante.ios : PlataformaVisitante.android;

  @override
  Future<ImagenElegida?> elegirImagen({int maxLado = 512, double calidad = 0.85}) async => null;
}
