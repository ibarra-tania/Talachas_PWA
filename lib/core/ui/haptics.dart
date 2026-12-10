import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Vocabulario háptico de la app.
///
/// Cada tipo de evento tiene una vibración distinta para que el trabajador
/// "sienta" el resultado sin mirar la pantalla (guantes, sol, prisa).
/// En web es un no-op.
abstract final class Haptics {
  /// Toque ligero: selección de chips, pestañas.
  static Future<void> seleccion() => _si(HapticFeedback.selectionClick);

  /// Disparo del obturador.
  static Future<void> obturador() => _si(HapticFeedback.mediumImpact);

  /// Operación completada (trabajo guardado, QR confirmado).
  static Future<void> exito() async {
    await _si(HapticFeedback.heavyImpact);
    await Future<void>.delayed(const Duration(milliseconds: 90));
    await _si(HapticFeedback.lightImpact);
  }

  /// Advertencia (GPS impreciso, permiso denegado).
  static Future<void> advertencia() => _si(HapticFeedback.vibrate);

  static Future<void> _si(Future<void> Function() f) =>
      kIsWeb ? Future.value() : f();
}
