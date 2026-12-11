import 'dart:ui' show Rect;

import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../../../core/error/failures.dart';
import '../../../core/error/result.dart';
import '../domain/protector_rostros.dart';

/// Fábrica para Android/iOS.
DetectorRostros crearDetectorRostros() => DetectorRostrosMlKit();

/// Detección de rostros 100 % en el dispositivo con Google ML Kit (modelo
/// empaquetado en la app: no envía la foto a ningún servidor ni requiere red).
///
/// Modo `accurate` con tamaño mínimo de 5 % del ancho: prioriza no dejar
/// escapar rostros pequeños al fondo de la obra sobre la velocidad.
class DetectorRostrosMlKit implements DetectorRostros {
  /// Crea el detector.
  DetectorRostrosMlKit()
    : _detector = FaceDetector(
        options: FaceDetectorOptions(
          performanceMode: FaceDetectorMode.accurate,
          minFaceSize: 0.05,
        ),
      );

  final FaceDetector _detector;

  @override
  Future<Result<List<Rect>>> detectar(String ruta) async {
    try {
      // fromFilePath respeta la orientación EXIF: las cajas quedan en la foto enderezada.
      final rostros = await _detector.processImage(
        InputImage.fromFilePath(ruta),
      );
      return Ok([for (final r in rostros) r.boundingBox]);
    } on Object {
      return const Err(
        CacheFailure(
          'No pudimos revisar si hay rostros. Toma la foto de nuevo.',
        ),
      );
    }
  }

  @override
  Future<void> cerrar() => _detector.close();
}
