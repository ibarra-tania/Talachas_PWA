import 'package:flutter/material.dart';

/// Paleta "obra limpia": neutros editoriales + un solo acento, el amarillo
/// del flexómetro que todo maestro trae en el cinturón.
///
/// Se lee con `context.colores` para que cada pantalla responda al modo
/// claro u oscuro sin condicionales.
///
/// | Token            | Claro     | Oscuro    | Uso                                         |
/// |------------------|-----------|-----------|---------------------------------------------|
/// | [fondo]          | `#FAFAFA` | `#0F172A` | Fondo de página                             |
/// | [fondoAlterno]   | `#F4F6F8` | `#131C30` | Bandas alternas de la landing, paneles      |
/// | [superficie]     | `#FFFFFF` | `#1E293B` | Fichas, hojas, diálogos, campos             |
/// | [superficieAlta] | `#EEF1F4` | `#273449` | Esqueletos, campos deshabilitados           |
/// | [borde]          | `#E2E8F0` | `#334155` | Divisores y contornos de 1 px               |
/// | [tinta]          | `#0F172A` | `#F1F5F9` | Texto principal                             |
/// | [tintaSuave]     | `#475569` | `#94A3B8` | Texto secundario                            |
/// | [acento]         | `#F5B800` | `#F5B800` | Relleno del botón principal y del marcador  |
/// | [primario]       | `#8A5A00` | `#F5B800` | El acento en texto, íconos y foco           |
/// | [sello]          | `#157A4A` | `#5CC98F` | Verificado / éxito                          |
/// | [alerta]         | `#B4530A` | `#F29B55` | Pendiente de una acción                     |
/// | [peligro]        | `#B42318` | `#F2837A` | Error y acciones destructivas               |
///
/// El amarillo no alcanza contraste como texto sobre blanco, así que en modo
/// claro el acento en texto baja a ocre ([primario], 5.9:1). Es el mismo tono,
/// no un segundo color. Contrastes medidos sobre [superficie]: tinta 17.4:1,
/// tintaSuave 7.5:1, sello 5.4:1, alerta 5.0:1, peligro 6.5:1 (claro);
/// tinta 13.9:1, tintaSuave 5.7:1, primario 8.7:1 (oscuro). Texto sobre
/// [acento]: [sobreAcento] 10.4:1.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  /// Crea una paleta.
  const AppColors({
    required this.brillo,
    required this.fondo,
    required this.fondoAlterno,
    required this.superficie,
    required this.superficieAlta,
    required this.borde,
    required this.tinta,
    required this.tintaSuave,
    required this.acento,
    required this.sobreAcento,
    required this.primario,
    required this.sobrePrimario,
    required this.sello,
    required this.alerta,
    required this.ladrillo,
    required this.peligro,
  });

  /// Modo claro.
  static const claro = AppColors(
    brillo: Brightness.light,
    fondo: Color(0xFFFAFAFA),
    fondoAlterno: Color(0xFFF4F6F8),
    superficie: Color(0xFFFFFFFF),
    superficieAlta: Color(0xFFEEF1F4),
    borde: Color(0xFFE2E8F0),
    tinta: Color(0xFF0F172A),
    tintaSuave: Color(0xFF475569),
    acento: Color(0xFFF5B800),
    sobreAcento: Color(0xFF0F172A),
    primario: Color(0xFF8A5A00),
    sobrePrimario: Color(0xFFFFFFFF),
    sello: Color(0xFF157A4A),
    alerta: Color(0xFFB4530A),
    ladrillo: Color(0xFF9A3412),
    peligro: Color(0xFFB42318),
  );

  /// Modo oscuro: carbón profundo; los rellenos se aclaran y el texto sobre
  /// ellos se oscurece (regla única para chips, botones y pastillas).
  static const oscuro = AppColors(
    brillo: Brightness.dark,
    fondo: Color(0xFF0F172A),
    fondoAlterno: Color(0xFF131C30),
    superficie: Color(0xFF1E293B),
    superficieAlta: Color(0xFF273449),
    borde: Color(0xFF334155),
    tinta: Color(0xFFF1F5F9),
    tintaSuave: Color(0xFF94A3B8),
    acento: Color(0xFFF5B800),
    sobreAcento: Color(0xFF0F172A),
    primario: Color(0xFFF5B800),
    sobrePrimario: Color(0xFF0F172A),
    sello: Color(0xFF5CC98F),
    alerta: Color(0xFFF29B55),
    ladrillo: Color(0xFFF29B55),
    peligro: Color(0xFFF2837A),
  );

  /// Claro u oscuro.
  final Brightness brillo;

  /// Fondo de página.
  final Color fondo;

  /// Bandas alternas y paneles laterales.
  final Color fondoAlterno;

  /// Fichas, hojas y diálogos.
  final Color superficie;

  /// Superficie hundida: esqueletos, miniaturas vacías.
  final Color superficieAlta;

  /// Divisores de 1 px (no se usan sombras).
  final Color borde;

  /// Texto principal.
  final Color tinta;

  /// Texto secundario.
  final Color tintaSuave;

  /// Amarillo flexómetro: solo como relleno (botón principal, marcador).
  final Color acento;

  /// Texto sobre [acento].
  final Color sobreAcento;

  /// El acento en texto, íconos, enlaces y foco (legible en ambos modos).
  final Color primario;

  /// Texto sobre rellenos fuertes ([primario], [tinta], [sello], [peligro]…).
  final Color sobrePrimario;

  /// Verificado / éxito: la tinta del sello.
  final Color sello;

  /// Pendiente de una acción del maestro.
  final Color alerta;

  /// Sin conexión.
  final Color ladrillo;

  /// Error destructivo.
  final Color peligro;

  /// Alias semántico de [sello].
  Color get exito => sello;

  /// `true` en modo oscuro.
  bool get esOscuro => brillo == Brightness.dark;

  // ---------------------------------------------------------------------------
  // Constantes que no cambian con el modo
  // ---------------------------------------------------------------------------

  /// Verde de WhatsApp (solo en el botón de WhatsApp, con texto oscuro).
  static const Color whatsapp = Color(0xFF25D366);

  /// Texto sobre el visor de cámara (siempre oscuro, para ver la foto sin reflejos).
  static const Color visorTexto = Color(0xFFF4F5F2);

  /// Texto secundario sobre el visor.
  static const Color visorTextoSuave = Color(0xFFB9C0C7);

  /// Paneles translúcidos sobre el visor.
  static const Color visorPanel = Color(0xCC0F172A);

  @override
  AppColors copyWith({Color? acento, Color? primario}) => AppColors(
        brillo: brillo,
        fondo: fondo,
        fondoAlterno: fondoAlterno,
        superficie: superficie,
        superficieAlta: superficieAlta,
        borde: borde,
        tinta: tinta,
        tintaSuave: tintaSuave,
        acento: acento ?? this.acento,
        sobreAcento: sobreAcento,
        primario: primario ?? this.primario,
        sobrePrimario: sobrePrimario,
        sello: sello,
        alerta: alerta,
        ladrillo: ladrillo,
        peligro: peligro,
      );

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      brillo: t < 0.5 ? brillo : other.brillo,
      fondo: l(fondo, other.fondo),
      fondoAlterno: l(fondoAlterno, other.fondoAlterno),
      superficie: l(superficie, other.superficie),
      superficieAlta: l(superficieAlta, other.superficieAlta),
      borde: l(borde, other.borde),
      tinta: l(tinta, other.tinta),
      tintaSuave: l(tintaSuave, other.tintaSuave),
      acento: l(acento, other.acento),
      sobreAcento: l(sobreAcento, other.sobreAcento),
      primario: l(primario, other.primario),
      sobrePrimario: l(sobrePrimario, other.sobrePrimario),
      sello: l(sello, other.sello),
      alerta: l(alerta, other.alerta),
      ladrillo: l(ladrillo, other.ladrillo),
      peligro: l(peligro, other.peligro),
    );
  }
}

/// Acceso corto a la paleta del tema actual.
extension ColoresContext on BuildContext {
  /// Paleta del modo vigente (claro u oscuro).
  AppColors get colores => Theme.of(this).extension<AppColors>() ?? AppColors.claro;
}
