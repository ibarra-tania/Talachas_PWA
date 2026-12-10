import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';
import 'tokens.dart';

/// Tema de Talachas: "obra limpia".
///
/// Decisiones (ver `docs/DISENO.md`):
/// * **Una sola familia: Archivo** (Omnibus-Type, Buenos Aires). Grotesca de
///   raíz tipográfica de imprenta y rótulo, con cifras tabulares para precios,
///   códigos y conteos. SemiBold (600) en títulos, Regular (400) en lectura.
/// * **Escala con interlineado en múltiplos de 8**: 12/16, 14/20, 16/24,
///   18/28, 21/28, 24/32, 28/32, 36/40, 44/48, 56/64.
/// * **Sin mayúsculas sostenidas ni tracking abierto** en etiquetas y botones.
/// * **Jerarquía por radio**: controles 8, fichas 12, hojas 20, chips en cápsula.
/// * **Bordes de 1 px en lugar de sombras.** La única pieza con relieve es el sello.
/// * Objetivos táctiles ≥ 48 dp: se usa con guantes y con prisa.
abstract final class AppTheme {
  /// Radio de controles (botones, campos).
  static const double radioControl = Radios.control;

  /// Radio de fichas y tarjetas.
  static const double radioFicha = Radios.ficha;

  /// Radio superior de hojas inferiores.
  static const double radioHoja = Radios.hoja;

  /// Familia de títulos (Archivo SemiBold salvo que [base] diga otra cosa).
  static TextStyle rotulo([TextStyle? base]) => GoogleFonts.archivo(
    textStyle: (base ?? const TextStyle()).copyWith(
      fontWeight: base?.fontWeight ?? FontWeight.w600,
    ),
  );

  /// Familia de lectura.
  static TextStyle lectura([TextStyle? base]) =>
      GoogleFonts.archivo(textStyle: base);

  /// Cifras tabulares: precios, códigos QR de respaldo, conteos que cambian.
  static TextStyle cifras([TextStyle? base]) =>
      GoogleFonts.archivo(textStyle: base)
          .copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

  /// Tema claro.
  static ThemeData get claro => _construir(AppColors.claro);

  /// Tema oscuro (carbón).
  static ThemeData get oscuro => _construir(AppColors.oscuro);

  static ThemeData _construir(AppColors c) {
    final scheme = ColorScheme(
      brightness: c.brillo,
      primary: c.primario,
      onPrimary: c.sobrePrimario,
      primaryContainer: c.acento,
      onPrimaryContainer: c.sobreAcento,
      secondary: c.tinta,
      onSecondary: c.fondo,
      tertiary: c.alerta,
      onTertiary: c.sobrePrimario,
      error: c.peligro,
      onError: c.sobrePrimario,
      surface: c.fondo,
      onSurface: c.tinta,
      surfaceContainerLowest: c.superficie,
      surfaceContainerLow: c.superficie,
      surfaceContainer: c.superficie,
      surfaceContainerHigh: c.superficie,
      surfaceContainerHighest: c.superficieAlta,
      onSurfaceVariant: c.tintaSuave,
      outline: c.borde,
      outlineVariant: c.borde,
      inverseSurface: c.tinta,
      onInverseSurface: c.fondo,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      brightness: c.brillo,
    );
    final cuerpo = GoogleFonts.archivoTextTheme(base.textTheme)
        .apply(bodyColor: c.tinta, displayColor: c.tinta);

    TextStyle? t(
      TextStyle? s,
      double tamano,
      double linea, {
      FontWeight peso = FontWeight.w600,
      double tracking = 0,
    }) => s?.copyWith(
      fontSize: tamano,
      height: linea / tamano,
      fontWeight: peso,
      letterSpacing: tracking,
    );

    final texto = cuerpo.copyWith(
      displayLarge: t(cuerpo.displayLarge, 56, 64, tracking: -1.4),
      displayMedium: t(cuerpo.displayMedium, 44, 48, tracking: -1),
      displaySmall: t(cuerpo.displaySmall, 36, 40, tracking: -0.6),
      headlineLarge: t(cuerpo.headlineLarge, 32, 40, tracking: -0.4),
      headlineMedium: t(cuerpo.headlineMedium, 28, 32, tracking: -0.3),
      headlineSmall: t(cuerpo.headlineSmall, 24, 32, tracking: -0.2),
      titleLarge: t(cuerpo.titleLarge, 21, 28, tracking: -0.1),
      titleMedium: t(cuerpo.titleMedium, 18, 24),
      titleSmall: t(cuerpo.titleSmall, 16, 24),
      bodyLarge: t(cuerpo.bodyLarge, 18, 28, peso: FontWeight.w400),
      bodyMedium: t(cuerpo.bodyMedium, 16, 24, peso: FontWeight.w400),
      bodySmall: t(
        cuerpo.bodySmall,
        14,
        20,
        peso: FontWeight.w400,
      )?.copyWith(color: c.tintaSuave),
      labelLarge: t(cuerpo.labelLarge, 16, 24),
      labelMedium: t(cuerpo.labelMedium, 14, 20),
      labelSmall: t(cuerpo.labelSmall, 12, 16, peso: FontWeight.w500),
    );

    final control = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Radios.control),
    );
    const etiquetaBoton = TextStyle(
      fontSize: 16,
      height: 1.5,
      fontWeight: FontWeight.w600,
      letterSpacing: 0,
    );
    OutlineInputBorder linea(Color color, [double ancho = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radios.control),
          borderSide: BorderSide(color: color, width: ancho),
        );
    // Foco visible para teclado: anillo de 2 px del color de la tinta.
    WidgetStateProperty<BorderSide?> contorno(Color normal) =>
        WidgetStateProperty.resolveWith(
          (s) => BorderSide(
            color: s.contains(WidgetState.focused) ? c.primario : normal,
            width: s.contains(WidgetState.focused) ? 2 : 1,
          ),
        );

    return base.copyWith(
      extensions: [c],
      scaffoldBackgroundColor: c.fondo,
      canvasColor: c.fondo,
      textTheme: texto,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
      focusColor: c.primario.withValues(alpha: 0.16),
      hoverColor: c.tinta.withValues(alpha: 0.04),
      splashFactory: InkSparkle.constantTurbulenceSeedSplashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: c.fondo,
        surfaceTintColor: Colors.transparent,
        foregroundColor: c.tinta,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: rotulo(
          TextStyle(fontSize: 21, height: 28 / 21, color: c.tinta),
        ),
        shape: Border(bottom: BorderSide(color: c.borde)),
      ),
      cardTheme: CardThemeData(
        color: c.superficie,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radios.ficha),
          side: BorderSide(color: c.borde),
        ),
      ),
      dividerTheme: DividerThemeData(color: c.borde, thickness: 1, space: 1),
      filledButtonTheme: FilledButtonThemeData(
        style:
            FilledButton.styleFrom(
              minimumSize: const Size(64, 48),
              padding: const EdgeInsets.symmetric(
                horizontal: Espacio.s3,
                vertical: Espacio.s1,
              ),
              backgroundColor: c.acento,
              foregroundColor: c.sobreAcento,
              disabledBackgroundColor: c.superficieAlta,
              disabledForegroundColor: c.tintaSuave,
              textStyle: etiquetaBoton,
              shape: control,
            ).copyWith(
              overlayColor: WidgetStatePropertyAll(
                c.sobreAcento.withValues(alpha: 0.08),
              ),
              side: WidgetStateProperty.resolveWith(
                (s) => s.contains(WidgetState.focused)
                    ? BorderSide(color: c.tinta, width: 2)
                    : BorderSide.none,
              ),
            ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(
            horizontal: Espacio.s3,
            vertical: Espacio.s1,
          ),
          foregroundColor: c.tinta,
          backgroundColor: c.superficie,
          textStyle: etiquetaBoton,
          shape: control,
        ).copyWith(side: contorno(c.tinta.withValues(alpha: 0.24))),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.tinta,
          textStyle: etiquetaBoton,
          shape: control,
          padding: const EdgeInsets.symmetric(
            horizontal: Espacio.s2,
            vertical: Espacio.s1,
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: c.tinta),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: c.acento,
        foregroundColor: c.sobreAcento,
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radios.ficha),
        ),
        extendedTextStyle: etiquetaBoton,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.superficie,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: Espacio.s2,
          vertical: Espacio.s2,
        ),
        border: linea(c.borde),
        enabledBorder: linea(c.tinta.withValues(alpha: 0.2)),
        focusedBorder: linea(c.primario, 2),
        errorBorder: linea(c.peligro),
        focusedErrorBorder: linea(c.peligro, 2),
        labelStyle: TextStyle(color: c.tintaSuave),
        hintStyle: TextStyle(color: c.tintaSuave.withValues(alpha: 0.8)),
        floatingLabelStyle: WidgetStateTextStyle.resolveWith(
          (s) => TextStyle(
            color: s.contains(WidgetState.error)
                ? c.peligro
                : (s.contains(WidgetState.focused) ? c.primario : c.tintaSuave),
            fontWeight: FontWeight.w600,
          ),
        ),
        errorStyle: TextStyle(color: c.peligro, fontSize: 14, height: 20 / 14),
        helperStyle: TextStyle(
          color: c.tintaSuave,
          fontSize: 14,
          height: 20 / 14,
        ),
        prefixIconColor: c.tintaSuave,
        suffixIconColor: c.tintaSuave,
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: c.superficie,
        selectedColor: c.tinta,
        checkmarkColor: c.fondo,
        side: BorderSide(color: c.borde),
        labelStyle: TextStyle(fontWeight: FontWeight.w600, color: c.tinta),
        secondaryLabelStyle: TextStyle(
          fontWeight: FontWeight.w600,
          color: c.fondo,
        ),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(
          horizontal: Espacio.s1,
          vertical: Espacio.s05,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: AppColors.visorTexto,
          selectedForegroundColor: AppColors.claro.tinta,
          foregroundColor: AppColors.visorTexto,
          side: const BorderSide(color: AppColors.visorTextoSuave),
          textStyle: etiquetaBoton,
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: c.tinta,
        unselectedLabelColor: c.tintaSuave,
        labelStyle: etiquetaBoton,
        unselectedLabelStyle: etiquetaBoton.copyWith(
          fontWeight: FontWeight.w500,
        ),
        indicatorColor: c.acento,
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: c.borde,
        overlayColor: WidgetStatePropertyAll(c.tinta.withValues(alpha: 0.04)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.superficie,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: c.superficie,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(Radios.hoja),
          ),
        ),
        showDragHandle: true,
        dragHandleColor: c.borde,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.superficie,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radios.ficha),
          side: BorderSide(color: c.borde),
        ),
        titleTextStyle: rotulo(
          TextStyle(fontSize: 21, height: 28 / 21, color: c.tinta),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: c.superficie,
        surfaceTintColor: Colors.transparent,
        indicatorColor: c.acento,
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            color: s.contains(WidgetState.selected)
                ? c.sobreAcento
                : c.tintaSuave,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => TextStyle(
            fontSize: 12,
            height: 16 / 12,
            fontWeight: s.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w500,
            color: s.contains(WidgetState.selected) ? c.tinta : c.tintaSuave,
          ),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: c.fondo,
        indicatorColor: c.acento,
        selectedIconTheme: IconThemeData(color: c.sobreAcento),
        unselectedIconTheme: IconThemeData(color: c.tintaSuave),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) =>
              s.contains(WidgetState.selected) ? c.sobreAcento : c.tintaSuave,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.acento : c.superficieAlta,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.acento : c.borde,
        ),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.tinta : c.tintaSuave,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) =>
              s.contains(WidgetState.selected) ? c.tinta : Colors.transparent,
        ),
        checkColor: WidgetStatePropertyAll(c.fondo),
        side: BorderSide(color: c.tintaSuave, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: c.tintaSuave,
        textColor: c.tinta,
        contentPadding: const EdgeInsets.symmetric(horizontal: Espacio.s2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radios.control),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: c.tinta,
          borderRadius: BorderRadius.circular(Radios.control),
        ),
        textStyle: TextStyle(color: c.fondo, fontSize: 14),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: c.superficie,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radios.ficha),
          side: BorderSide(color: c.borde),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: c.tinta,
        contentTextStyle: TextStyle(color: c.fondo, fontSize: 16),
        actionTextColor: c.esOscuro ? c.fondo : c.acento,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radios.control),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: c.primario,
        linearTrackColor: c.superficieAlta,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: c.tinta,
        selectionColor: c.acento.withValues(alpha: 0.4),
        selectionHandleColor: c.primario,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }
}
