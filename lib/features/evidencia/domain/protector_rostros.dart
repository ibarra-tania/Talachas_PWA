import 'dart:math';
import 'dart:ui' show Rect;

import '../../../core/error/result.dart';

/// Detecta rostros en la foto recién tomada (en el dispositivo, sin red).
///
/// Las cajas se expresan en píxeles de la foto **original enderezada**
/// (misma orientación que produce `img.bakeOrientation`).
abstract interface class DetectorRostros {
  /// Detecta rostros en el archivo de [ruta].
  Future<Result<List<Rect>>> detectar(String ruta);

  /// Libera el modelo.
  Future<void> cerrar();
}

/// Reglas puras (sin plataforma) para convertir detecciones en zonas a
/// difuminar. Son deliberadamente generosas: un rostro mal cubierto es una
/// fuga de privacidad, un borde de más difuminado no.
abstract final class ZonasPrivadas {
  /// Margen extra alrededor de cada caja (25 % por lado: pelo, orejas, barbilla).
  static const double margen = 0.25;

  /// Escala, amplía y recorta cada caja al tamaño de la imagen preparada.
  ///
  /// [escala] es `anchoPreparado / anchoOriginalEnderezado`.
  static List<Rect> desdeDetecciones(
    List<Rect> cajasOriginales, {
    required double escala,
    required int ancho,
    required int alto,
    double margen = ZonasPrivadas.margen,
  }) {
    final limites = Rect.fromLTWH(0, 0, ancho.toDouble(), alto.toDouble());
    return [
      for (final c in cajasOriginales)
        if (c.width > 0 && c.height > 0)
          Rect.fromLTRB(
            c.left * escala - c.width * escala * margen,
            c.top * escala - c.height * escala * margen,
            c.right * escala + c.width * escala * margen,
            c.bottom * escala + c.height * escala * margen,
          ).intersect(limites),
    ].where((r) => r.width >= 1 && r.height >= 1).toList();
  }

  /// Intensidad del desenfoque: proporcional al rostro para que uno grande no
  /// quede reconocible, con mínimo de 8 px.
  static double sigmaPara(Rect zona) =>
      max(8, max(zona.width, zona.height) * 0.12);
}
