import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talachas/core/network/estado_red.dart';
import 'package:talachas/core/theme/app_colors.dart';
import 'package:talachas/core/theme/app_theme.dart';
import 'package:talachas/core/ui/banner_conectividad.dart';
import 'package:talachas/core/ui/web/estructura_web.dart';
import 'package:talachas/features/perfil_publico/domain/perfil_publico.dart';
import 'package:talachas/features/perfil_publico/presentation/widgets/tarjeta_maestro.dart';

double _relacionContraste(Color a, Color b) {
  double lum(Color c) {
    double canal(double v) => v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
    return 0.2126 * canal(c.r) + 0.7152 * canal(c.g) + 0.0722 * canal(c.b);
  }

  final l1 = lum(a);
  final l2 = lum(b);
  return (math.max(l1, l2) + 0.05) / (math.min(l1, l2) + 0.05);
}

void main() {
  group('Contraste accesible WCAG AA en AppColors', () {
    test('modo claro cumple ≥ 4.5:1 en pares críticos y QR', () {
      const c = AppColors.claro;
      expect(_relacionContraste(c.tinta, c.superficie), greaterThanOrEqualTo(4.5));
      expect(_relacionContraste(c.tintaSuave, c.superficie), greaterThanOrEqualTo(4.5));
      expect(_relacionContraste(c.primario, c.superficie), greaterThanOrEqualTo(4.5));
      expect(_relacionContraste(c.sobreAcento, c.acento), greaterThanOrEqualTo(4.5));
      expect(_relacionContraste(c.sobreAcento, AppColors.whatsapp), greaterThanOrEqualTo(4.5));
      expect(_relacionContraste(c.sobrePrimario, c.primario), greaterThanOrEqualTo(4.5));
      expect(_relacionContraste(c.sobrePrimario, c.sello), greaterThanOrEqualTo(4.5));
      expect(_relacionContraste(c.sobrePrimario, c.alerta), greaterThanOrEqualTo(4.5));
      expect(_relacionContraste(c.sobrePrimario, c.peligro), greaterThanOrEqualTo(4.5));
      expect(_relacionContraste(c.sobrePrimario, c.ladrillo), greaterThanOrEqualTo(4.5));
      expect(_relacionContraste(c.tinta, Colors.white), greaterThanOrEqualTo(4.5));
    });

    test('modo oscuro cumple ≥ 4.5:1 en pares críticos y botones', () {
      const c = AppColors.oscuro;
      expect(_relacionContraste(c.tinta, c.superficie), greaterThanOrEqualTo(4.5));
      expect(_relacionContraste(c.tintaSuave, c.superficie), greaterThanOrEqualTo(4.5));
      expect(_relacionContraste(c.primario, c.superficie), greaterThanOrEqualTo(4.5));
      expect(_relacionContraste(c.sobreAcento, c.acento), greaterThanOrEqualTo(4.5));
      expect(_relacionContraste(c.sobreAcento, AppColors.whatsapp), greaterThanOrEqualTo(4.5));
      expect(_relacionContraste(c.sobrePrimario, c.primario), greaterThanOrEqualTo(4.5));
      expect(_relacionContraste(c.sobrePrimario, c.sello), greaterThanOrEqualTo(4.5));
      expect(_relacionContraste(c.sobrePrimario, c.alerta), greaterThanOrEqualTo(4.5));
      expect(_relacionContraste(c.sobrePrimario, c.peligro), greaterThanOrEqualTo(4.5));
      expect(_relacionContraste(c.sobrePrimario, c.ladrillo), greaterThanOrEqualTo(4.5));
    });
  });

  group('Componentes responsivos sin RenderFlex overflow', () {
    final maestro = PerfilPublico(
      slug: 'maestro-largo-prueba',
      nombre: 'Maestro José Guadalupe Hernández Rodríguez',
      oficio: 'electricista',
      colonia: 'Colonia Narvarte Poniente',
      municipio: 'Benito Juárez',
      trabajosVerificados: 18,
      reputacion: 4.9,
      numResenas: 24,
      numAvales: 4,
      insigniaAvalado: true,
      verificado: true,
      miembroDesde: DateTime(2025, 1, 15),
      aceptaWhatsapp: true,
    );

    Future<void> montarEn(WidgetTester tester, Size tamano, Widget hijo) async {
      tester.view.physicalSize = tamano;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.claro,
          home: Scaffold(body: hijo),
        ),
      );
      await tester.pump();
    }

    for (final (nombre, tamano, enRejilla) in [
      ('móvil 360x800', const Size(360, 800), false),
      ('tableta 768x1024', const Size(768, 1024), true),
      ('escritorio 1440x900', const Size(1440, 900), true),
    ]) {
      testWidgets('TarjetaMaestro, BannerConectividad, EncabezadoWeb y PieWeb sin overflow en $nombre', (tester) async {
        await montarEn(
          tester,
          tamano,
          SingleChildScrollView(
            child: Column(
              children: [
                EncabezadoWeb(
                  enlaces: [
                    EnlaceNav('Cómo funciona', () {}),
                    EnlaceNav('Seguridad', () {}),
                    EnlaceNav('Directorio', () {}),
                  ],
                  acciones: [TextButton(onPressed: () {}, child: const Text('Entrar'))],
                ),
                const BannerConectividad(red: EstadoRed.sinConexion, pendientes: 2),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: SizedBox(
                    height: enRejilla ? 324 : null,
                    width: enRejilla ? 340 : double.infinity,
                    child: TarjetaMaestro(perfil: maestro, enRejilla: enRejilla, onTap: () {}),
                  ),
                ),
                const PieWeb(),
              ],
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.text('Maestro José Guadalupe Hernández Rodríguez'), findsOneWidget);
        expect(find.text('Sin conexión. 2 trabajos guardados en el teléfono'), findsOneWidget);
      });
    }
  });
}
