/// Medidas del sistema de diseño: retícula de 8 pt, radios por jerarquía y
/// duraciones de movimiento. Ningún widget debería escribir un número suelto
/// que no salga de aquí.
library;

/// Retícula de 8 pt. [s05] (4) solo para ajustes ópticos dentro de un control.
abstract final class Espacio {
  /// 4 — ajuste óptico (ícono ↔ texto).
  static const double s05 = 4;

  /// 8 — separación mínima entre elementos relacionados.
  static const double s1 = 8;

  /// 16 — margen interno de controles y fichas compactas.
  static const double s2 = 16;

  /// 24 — margen lateral en móvil; separación entre grupos.
  static const double s3 = 24;

  /// 32 — margen interno de fichas amplias.
  static const double s4 = 32;

  /// 48 — separación entre bloques.
  static const double s6 = 48;

  /// 64 — separación entre secciones en móvil.
  static const double s8 = 64;

  /// 96 — separación entre secciones en escritorio.
  static const double s12 = 96;

  /// 128 — aire del hero en escritorio.
  static const double s16 = 128;

  /// Ancho máximo del contenido (12 columnas de 80 + 11 medianiles de 24 ≈ 1200).
  static const double anchoMaximo = 1200;

  /// Ancho de lectura cómodo (≈ 66 caracteres a 18 px).
  static const double anchoLectura = 640;

  /// Margen lateral según el ancho de la ventana.
  static double margen(double ancho) =>
      ancho >= 1024 ? s6 : (ancho >= 600 ? s4 : s3);
}

/// Radios por jerarquía (no un radio único para todo).
abstract final class Radios {
  /// Controles: botones, campos, chips de filtro rectos.
  static const double control = 8;

  /// Fichas, tarjetas y diálogos.
  static const double ficha = 12;

  /// Borde superior de hojas inferiores y la maqueta del teléfono.
  static const double hoja = 20;
}

/// Duraciones: el movimiento responde a una acción, nunca decora.
abstract final class Duracion {
  /// Cambios de estado inmediatos (hover, foco, selección).
  static const rapida = Duration(milliseconds: 120);

  /// Aparición de contenido tras una acción.
  static const media = Duration(milliseconds: 240);

  /// El único momento orquestado: el sello que cae sobre la ficha del hero.
  static const sello = Duration(milliseconds: 520);
}
