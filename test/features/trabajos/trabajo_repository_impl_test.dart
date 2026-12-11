import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:talachas/core/error/result.dart';
import 'package:talachas/features/trabajos/data/datasources/local_database_service.dart';
import 'package:talachas/features/trabajos/data/datasources/trabajo_remote_datasource.dart';
import 'package:talachas/features/trabajos/data/repositories/trabajo_repository_impl.dart';
import 'package:talachas/features/trabajos/domain/entities/fuente_foto.dart';
import 'package:talachas/features/trabajos/domain/entities/trabajo.dart';

import '../../helpers/fixtures.dart';

class _MockRemoto extends Mock implements TrabajoRemoteDataSource {}

/// Lecturas que dependen de la nube: fotos ya subidas (cuyo JPEG local se
/// borró) y el estado de verificación que cambia cuando el cliente confirma.
void main() {
  const uid = '11111111-1111-4111-8111-111111111111';
  late LocalDatabaseService local;
  late _MockRemoto remoto;
  late Set<String> archivosEnTelefono;
  final ahora = DateTime.utc(2026, 11, 5, 12);

  TrabajoRepositoryImpl crear() => TrabajoRepositoryImpl(
    local,
    remoto: remoto,
    existeArchivo: archivosEnTelefono.contains,
    reloj: () => ahora,
  );

  /// Simula que la cola ya subió el trabajo.
  Future<void> sincronizar() async {
    final (:reclamados, omitidos: _) = await local.reclamarListos(
      limite: 10,
      ahora: ahora,
    );
    for (final e in reclamados) {
      await local.completar(e);
    }
  }

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    local = await LocalDatabaseService.abrir(
      factory: databaseFactoryFfi,
      ruta: inMemoryDatabasePath,
    );
    remoto = _MockRemoto();
    archivosEnTelefono = {};
    when(() => remoto.uidActual).thenReturn(uid);
  });

  tearDown(() => local.cerrar());

  group('fuentesFotos', () {
    test(
      'usa el archivo local si sigue en el teléfono (sin pedir firmas)',
      () async {
        final t = trabajo();
        archivosEnTelefono.addAll(t.fotos.map((f) => f.rutaLocal));

        final fuentes = await crear().fuentesFotos(t.fotos);

        expect(fuentes.values, everyElement(isA<FotoLocal>()));
        verifyNever(() => remoto.firmarFotos(any()));
      },
    );

    test(
      'si el JPEG ya se borró tras sincronizar, firma la ruta del bucket',
      () async {
        final t = trabajo();
        when(() => remoto.firmarFotos(any())).thenAnswer(
          (i) async => {
            for (final r in i.positionalArguments.first as List<String>)
              r: 'https://firmada/$r',
          },
        );

        final fuentes = await crear().fuentesFotos(t.fotos);

        expect(fuentes['f-1'], isA<FotoRemota>());
        expect(
          (fuentes['f-1']! as FotoRemota).url,
          'https://firmada/$uid/$trabajoId/f-1.jpg',
        );
      },
    );

    test(
      'reutiliza las URL firmadas (una sola petición para dos lecturas)',
      () async {
        final t = trabajo();
        when(() => remoto.firmarFotos(any())).thenAnswer(
          (i) async => {
            for (final r in i.positionalArguments.first as List<String>)
              r: 'https://firmada/$r',
          },
        );
        final repo = crear();

        await repo.fuentesFotos(t.fotos);
        await repo.fuentesFotos(t.fotos);

        verify(() => remoto.firmarFotos(any())).called(1);
      },
    );

    test(
      'sin señal la foto queda "no disponible" en vez de romper la pantalla',
      () async {
        when(() => remoto.firmarFotos(any()))
            .thenThrow(Exception('SocketException'));

        final fuentes = await crear().fuentesFotos(trabajo().fotos);

        expect(fuentes.values, everyElement(isA<FotoNoDisponible>()));
      },
    );
  });

  group('refrescarEstados', () {
    test(
      'cuando el cliente confirma, el trabajo local pasa a verificado',
      () async {
        await local.insertarTrabajoConFotos(trabajo(), ahora: ahora);
        await sincronizar();
        when(() => remoto.estados(any()))
            .thenAnswer((_) async => {trabajoId: 'verificado'});

        final r = await crear().refrescarEstados();

        expect((r as Ok<int>).value, 1);
        expect(
          (await local.obtenerTrabajo(trabajoId))!.estado,
          EstadoTrabajo.verificado,
        );
      },
    );

    test('no consulta trabajos que aún no se suben', () async {
      await local.insertarTrabajoConFotos(trabajo(), ahora: ahora);

      final r = await crear().refrescarEstados();

      expect((r as Ok<int>).value, 0);
      verifyNever(() => remoto.estados(any()));
    });

    test('sin red conserva lo último conocido y reporta el fallo', () async {
      await local.insertarTrabajoConFotos(trabajo(), ahora: ahora);
      await sincronizar();
      when(() => remoto.estados(any()))
          .thenThrow(Exception('SocketException: Failed host lookup'));

      final r = await crear().refrescarEstados();

      expect(r, isA<Err<int>>());
      expect(
        (await local.obtenerTrabajo(trabajoId))!.estado,
        EstadoTrabajo.pendienteConfirmacion,
      );
    });
  });
}
