import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// Tema de Talachas: "libreta de obra con sello".
///
/// Decisiones (ver `docs/DISENO.md`):
/// * **Dos familias, roles distintos.** *Big Shoulders Display* —condensada,
///   heredera de la rotulación de letreros— solo en títulos; *Atkinson
///   Hyperlegible*, diseñada para personas con baja visión, en todo lo que se
///   lee. Escala modular 1.25 a partir de 16 px.
/// * **Sin mayúsculas sostenidas ni tracking abierto** en etiquetas y botones:
///   frases cortas en tono de conversación.
/// * **Jerarquía por radio**, no un radio único: botones y campos 4 px (precisos,
///   de herramienta), fichas 12 px, chips en cápsula, hojas inferiores 20 px.
/// * **Bordes de 1 px en lugar de sombras.** La única pieza "con relieve" es el sello.
/// * Objetivos táctiles ≥ 48 dp: se usa con guantes y con prisa.
abstract final class AppTheme {
  /// Radio de controles (botones, campos).
  static const double radioControl = 4;

  /// Radio de fichas y tarjetas.
  static const double radioFicha = 12;

  /// Radio superior de hojas inferiores.
  static const double radioHoja = 20;

  /// Familia de títulos.
  static TextStyle rotulo([TextStyle? base]) => GoogleFonts.bigShouldersDisplay(textStyle: base);

  /// Familia de lectura.
  static TextStyle lectura([TextStyle? base]) => GoogleFonts.atkinsonHyperlegible(textStyle: base);

  /// Tema claro (único): máxima legibilidad a pleno sol.
  static ThemeData get claro {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.primario,
      onPrimary: AppColors.sobrePrimario,
      secondary: AppColors.sello,
      onSecondary: AppColors.sobrePrimario,
      tertiary: AppColors.alerta,
      onTertiary: AppColors.sobrePrimario,
      error: AppColors.peligro,
      onError: AppColors.sobrePrimario,
      surface: AppColors.fondo,
      onSurface: AppColors.tinta,
      surfaceContainerLowest: AppColors.superficie,
      surfaceContainerLow: AppColors.superficie,
      surfaceContainer: AppColors.superficie,
      surfaceContainerHigh: AppColors.superficie,
      surfaceContainerHighest: AppColors.superficieAlta,
      onSurfaceVariant: AppColors.tintaSuave,
      outline: AppColors.borde,
      outlineVariant: AppColors.borde,
    );

    final base = ThemeData(useMaterial3: true, colorScheme: scheme);
    final cuerpo = GoogleFonts.atkinsonHyperlegibleTextTheme(base.textTheme)
        .apply(bodyColor: AppColors.tinta, displayColor: AppColors.tinta);
    TextStyle? titulo(TextStyle? s, double tamano, {double alto = 1.05}) =>
        rotulo(s).copyWith(fontSize: tamano, fontWeight: FontWeight.w800, height: alto, letterSpacing: 0);

    final texto = cuerpo.copyWith(
      displayLarge: titulo(cuerpo.displayLarge, 61),
      displayMedium: titulo(cuerpo.displayMedium, 49),
      displaySmall: titulo(cuerpo.displaySmall, 39),
      headlineLarge: titulo(cuerpo.headlineLarge, 39),
      headlineMedium: titulo(cuerpo.headlineMedium, 31),
      headlineSmall: titulo(cuerpo.headlineSmall, 25, alto: 1.1),
      titleLarge: titulo(cuerpo.titleLarge, 25, alto: 1.1),
      titleMedium: cuerpo.titleMedium?.copyWith(fontSize: 18, fontWeight: FontWeight.w700, height: 1.3),
      titleSmall: cuerpo.titleSmall?.copyWith(fontSize: 16, fontWeight: FontWeight.w700),
      bodyLarge: cuerpo.bodyLarge?.copyWith(fontSize: 17, height: 1.5),
      bodyMedium: cuerpo.bodyMedium?.copyWith(fontSize: 16, height: 1.5),
      bodySmall: cuerpo.bodySmall?.copyWith(fontSize: 14, height: 1.45, color: AppColors.tintaSuave),
      labelLarge: cuerpo.labelLarge?.copyWith(fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: 0),
      labelMedium: cuerpo.labelMedium?.copyWith(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: 0),
    );

    final control = RoundedRectangleBorder(borderRadius: BorderRadius.circular(radioControl));
    const etiquetaBoton = TextStyle(fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: 0);
    OutlineInputBorder linea(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(radioControl),
          borderSide: BorderSide(color: c, width: w),
        );

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.fondo,
      textTheme: texto,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.fondo,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.tinta,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: rotulo(const TextStyle(fontSize: 27, fontWeight: FontWeight.w800, color: AppColors.tinta)),
        shape: const Border(bottom: BorderSide(color: AppColors.borde)),
      ),
      cardTheme: CardThemeData(
        color: AppColors.superficie,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radioFicha),
          side: const BorderSide(color: AppColors.borde),
        ),
      ),
      dividerTheme: const DividerThemeData(color: AppColors.borde, thickness: 1, space: 1),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 52),
          backgroundColor: AppColors.primario,
          foregroundColor: AppColors.sobrePrimario,
          disabledBackgroundColor: AppColors.superficieAlta,
          disabledForegroundColor: AppColors.tintaSuave,
          textStyle: etiquetaBoton,
          shape: control,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 52),
          foregroundColor: AppColors.tinta,
          backgroundColor: AppColors.superficie,
          side: const BorderSide(color: AppColors.tinta, width: 1.5),
          textStyle: etiquetaBoton,
          shape: control,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AppColors.primario, textStyle: etiquetaBoton, shape: control),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.primario,
        foregroundColor: AppColors.sobrePrimario,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radioFicha)),
        extendedTextStyle: etiquetaBoton,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.superficie,
        border: linea(AppColors.borde),
        enabledBorder: linea(AppColors.borde),
        focusedBorder: linea(AppColors.primario, 2),
        errorBorder: linea(AppColors.peligro),
        labelStyle: const TextStyle(color: AppColors.tintaSuave),
        floatingLabelStyle: const TextStyle(color: AppColors.primario, fontWeight: FontWeight.w700),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: AppColors.superficie,
        selectedColor: AppColors.tinta,
        checkmarkColor: AppColors.sobrePrimario,
        side: const BorderSide(color: AppColors.borde),
        labelStyle: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.tinta),
        shape: const StadiumBorder(),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: AppColors.visorTexto,
          selectedForegroundColor: AppColors.tinta,
          foregroundColor: AppColors.visorTexto,
          side: const BorderSide(color: AppColors.visorTextoSuave),
          textStyle: etiquetaBoton,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.superficie,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(radioHoja))),
        showDragHandle: true,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.superficie,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radioFicha)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.superficie,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.tinta,
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(color: s.contains(WidgetState.selected) ? AppColors.sobrePrimario : AppColors.tintaSuave),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => TextStyle(
            fontSize: 13,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
            color: s.contains(WidgetState.selected) ? AppColors.tinta : AppColors.tintaSuave,
          ),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? AppColors.sobrePrimario : AppColors.tintaSuave,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? AppColors.primario : AppColors.superficieAlta,
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.tinta,
        contentTextStyle: TextStyle(color: AppColors.sobrePrimario),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.primario),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }
}
