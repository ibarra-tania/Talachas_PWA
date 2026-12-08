import 'package:flutter/material.dart';

/// Paleta "libreta de obra con sello".
///
/// Tema claro a propósito: el maestro consulta la app a pleno sol, donde un
/// fondo claro con tinta oscura se lee mejor que uno oscuro. Los colores salen
/// del oficio y de los trámites mexicanos:
///
/// | Token        | Hex       | De dónde sale                                   |
/// |--------------|-----------|-------------------------------------------------|
/// | [fondo]      | `#EEF0EB` | Cemento recién aplanado                         |
/// | [superficie] | `#FFFFFF` | Hoja de la libreta                              |
/// | [tinta]      | `#1D2228` | Grafito de lápiz de carpintero                  |
/// | [primario]   | `#2141B5` | Añil: tinta de los planos y de las casas pintadas |
/// | [sello]      | `#5B2B93` | Tinta morada de los sellos oficiales            |
/// | [ladrillo]   | `#A63D17` | Ladrillo rojo recocido                          |
///
/// Contraste medido sobre [superficie]: tinta 16.1:1, tintaSuave 6.5:1,
/// primario 8.6:1, sello 9.5:1, ladrillo 6.3:1 (todos ≥ WCAG AA).
abstract final class AppColors {
  /// Fondo de pantalla (cemento).
  static const Color fondo = Color(0xFFEEF0EB);

  /// Fichas, hojas y diálogos.
  static const Color superficie = Color(0xFFFFFFFF);

  /// Superficie hundida: campos deshabilitados, esqueletos, miniaturas vacías.
  static const Color superficieAlta = Color(0xFFE2E5DE);

  /// Bordes de 1 px (no se usan sombras).
  static const Color borde = Color(0xFFC6CBC3);

  /// Texto principal.
  static const Color tinta = Color(0xFF1D2228);

  /// Texto secundario.
  static const Color tintaSuave = Color(0xFF56606A);

  /// Acción principal y enlaces.
  static const Color primario = Color(0xFF2141B5);

  /// Texto e íconos sobre [primario], [sello], [ladrillo] y [alerta].
  static const Color sobrePrimario = Color(0xFFFFFFFF);

  /// Verificado: el sello morado es el único elemento llamativo de la marca.
  static const Color sello = Color(0xFF5B2B93);

  /// Sin conexión.
  static const Color ladrillo = Color(0xFFA63D17);

  /// Pendiente de una acción del maestro (p. ej. falta confirmación).
  static const Color alerta = Color(0xFFB4540A);

  /// Error destructivo.
  static const Color peligro = Color(0xFFB3261E);

  /// Verde de WhatsApp (solo en el botón de WhatsApp, con texto [tinta]).
  static const Color whatsapp = Color(0xFF25D366);

  // ---------------------------------------------------------------------------
  // Visor de cámara: único lugar oscuro (la foto debe verse sin reflejos).
  // ---------------------------------------------------------------------------

  /// Texto sobre el visor.
  static const Color visorTexto = Color(0xFFF4F5F2);

  /// Texto secundario sobre el visor.
  static const Color visorTextoSuave = Color(0xFFB9C0C7);

  /// Paneles translúcidos sobre el visor.
  static const Color visorPanel = Color(0xCC14181D);
}
