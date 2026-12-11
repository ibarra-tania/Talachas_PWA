import 'dart:ui' show Rect;

import '../../../core/error/failures.dart';
import '../../../core/error/result.dart';
import '../domain/protector_rostros.dart';

/// Fábrica para web: falla cerrado (sin detector no se acepta la foto).
DetectorRostros crearDetectorRostros() => const _SinDetector();

class _SinDetector implements DetectorRostros {
  const _SinDetector();

  @override
  Future<Result<List<Rect>>> detectar(String ruta) async => const Err(
    PermissionFailure('La detección de rostros solo existe en la app nativa.'),
  );

  @override
  Future<void> cerrar() async {}
}
