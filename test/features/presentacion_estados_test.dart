import 'package:flutter_test/flutter_test.dart';
import 'package:talachas/core/theme/app_colors.dart';
import 'package:talachas/features/perfil/domain/mi_perfil.dart';
import 'package:talachas/features/trabajos/domain/entities/trabajo.dart';
import 'package:talachas/features/trabajos/presentation/pages/mis_trabajos_page.dart';
import 'package:talachas/features/trabajos/presentation/widgets/estado_visual.dart';

import '../helpers/fixtures.dart';

/// Reglas de presentación que responden "¿por qué no aparece mi trabajo?".
void main() {
  Trabajo con(
    EstadoSync sync, [
    EstadoTrabajo estado = EstadoTrabajo.pendienteConfirmacion,
  ]) => trabajo().copyWith(estadoSync: sync, estado: estado);

  group('EstadoVisual', () {
    test(
      'subido sin confirmar: va en el paso de confirmación y pide el QR',
      () {
        final e = EstadoVisual.de(
          con(EstadoSync.sincronizado),
          AppColors.claro,
        );
        expect(e.etiqueta, 'Falta confirmación');
        expect(e.actual, EtapaRecorrido.confirmado);
        expect(e.siguiente, contains('QR'));
      },
    );

    test('en el teléfono: falta subirlo', () {
      expect(
        EstadoVisual.de(con(EstadoSync.pendiente), AppColors.claro).actual,
        EtapaRecorrido.subido,
      );
    });

    test('verificado: recorrido completo', () {
      final e = EstadoVisual.de(
        con(EstadoSync.sincronizado, EstadoTrabajo.verificado),
        AppColors.claro,
      );
      expect(e.completadas, 4);
      expect(e.actual, isNull);
    });

    test('fallido se marca como error en el paso de subida', () {
      final e = EstadoVisual.de(con(EstadoSync.fallido), AppColors.claro);
      expect(e.error, isTrue);
      expect(e.actual, EtapaRecorrido.subido);
    });
  });

  group('FiltroTrabajos', () {
    final lista = [
      con(EstadoSync.pendiente),
      con(EstadoSync.fallido),
      con(EstadoSync.sincronizado),
      con(EstadoSync.sincronizado, EstadoTrabajo.verificado),
    ];
    int cuenta(FiltroTrabajos f) => lista.where(f.incluye).length;

    test('cada trabajo cae en exactamente un filtro (además de "todos")', () {
      expect(cuenta(FiltroTrabajos.todos), 4);
      expect(cuenta(FiltroTrabajos.telefono), 2);
      expect(cuenta(FiltroTrabajos.confirmar), 1);
      expect(cuenta(FiltroTrabajos.verificados), 1);
    });

    test('un parámetro desconocido en la URL cae en "todos"', () {
      expect(FiltroTrabajos.desdeParametro('xyz'), FiltroTrabajos.todos);
      expect(
        FiltroTrabajos.desdeParametro('confirmar'),
        FiltroTrabajos.confirmar,
      );
    });
  });

  group('MiPerfil', () {
    const generico = MiPerfil(
      id: 'u',
      slug: 'm-cdc12f75a2be',
      nombre: 'Maestro CDC1',
    );

    test('el perfil recién creado se reconoce como incompleto', () {
      expect(generico.pendientes, hasLength(4));
      expect(generico.completitud, 0);
    });

    test('perfil completo no tiene pendientes', () {
      const completo = MiPerfil(
        id: 'u',
        slug: 's',
        nombre: 'Juan Pérez',
        oficio: 'plomero',
        colonia: 'Centro',
        bio: 'Instalo tinacos.',
      );
      expect(completo.pendientes, isEmpty);
      expect(completo.completitud, 1);
    });
  });
}
