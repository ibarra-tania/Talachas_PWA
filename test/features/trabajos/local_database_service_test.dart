import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:talachas/features/trabajos/data/datasources/local_database_service.dart';
import 'package:talachas/features/trabajos/domain/entities/trabajo.dart';

import '../../helpers/fixtures.dart';

/// Pruebas contra SQLite real (FFI, en memoria): validan el SQL de la cola,
/// la atomicidad y el arrendamiento que evita envíos duplicados.
void main() {
  late LocalDatabaseService db;
  final t0 = DateTime.utc(2026, 11, 2, 12);

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    db = await LocalDatabaseService.abrir(
      factory: databaseFactoryFfi,
      ruta: inMemoryDatabasePath,
    );
  });

  tearDown(() => db.cerrar());

  test('guarda trabajo + fotos + elemento de cola de forma atómica', () async {
    await db.insertarTrabajoConFotos(trabajo(), ahora: t0);

    final leido = await db.obtenerTrabajo(trabajoId);
    expect(leido, isNotNull);
    expect(leido!.fotos, hasLength(2));
    expect(leido.estadoSync, EstadoSync.pendiente);
    expect(leido.sello, trabajo().sello);
    expect(await db.contarPendientes(), 1);
  });

  test(
    'un trabajo duplicado se rechaza sin dejar basura (transacción)',
    () async {
      await db.insertarTrabajoConFotos(trabajo(), ahora: t0);
      await expectLater(
        db.insertarTrabajoConFotos(trabajo(), ahora: t0),
        throwsA(isA<DatabaseException>()),
      );
      expect(await db.contarPendientes(), 1);
    },
  );

  test(
    'el arrendamiento impide que dos procesos tomen el mismo elemento',
    () async {
      await db.insertarTrabajoConFotos(trabajo(), ahora: t0);

      final primero = await db.reclamarListos(limite: 10, ahora: t0);
      final segundo = await db.reclamarListos(
        limite: 10,
        ahora: t0.add(const Duration(seconds: 30)),
      );

      expect(primero.reclamados, hasLength(1));
      expect(segundo.reclamados, isEmpty);
      expect(
        (await db.obtenerTrabajo(trabajoId))!.estadoSync,
        EstadoSync.enviando,
      );

      // Si el proceso muere, el arriendo expira y otro puede retomarlo.
      final tercero = await db.reclamarListos(
        limite: 10,
        ahora: t0.add(const Duration(minutes: 3)),
      );
      expect(tercero.reclamados, hasLength(1));
    },
  );

  test('un fallo respeta el backoff y suma el intento', () async {
    await db.insertarTrabajoConFotos(trabajo(), ahora: t0);
    final e = (await db.reclamarListos(limite: 1, ahora: t0)).reclamados.single;

    await db.registrarFallo(
      e,
      error: 'NetworkFailure',
      proximoIntento: t0.add(const Duration(minutes: 1)),
      agotado: false,
    );

    expect(
      (await db.reclamarListos(
        limite: 1,
        ahora: t0.add(const Duration(seconds: 30)),
      )).reclamados,
      isEmpty,
    );
    final reintento = (await db.reclamarListos(
      limite: 1,
      ahora: t0.add(const Duration(minutes: 2)),
    )).reclamados.single;
    expect(reintento.intentos, 1);
  });

  test('completar vacía la cola y marca sincronizado; las fotos subidas se recuerdan', () async {
    await db.insertarTrabajoConFotos(trabajo(), ahora: t0);
    await db.marcarFotoSubida('f-antes');
    final e = (await db.reclamarListos(limite: 1, ahora: t0)).reclamados.single;

    await db.completar(e);

    final t = (await db.obtenerTrabajo(trabajoId))!;
    expect(await db.contarPendientes(), 0);
    expect(t.estadoSync, EstadoSync.sincronizado);
    expect(t.fotos.firstWhere((f) => f.id == 'f-antes').subida, isTrue);
  });

  test(
    'agotar intentos deja el trabajo fallido y "reintentar" lo reactiva',
    () async {
      await db.insertarTrabajoConFotos(trabajo(), ahora: t0);
      final e = (await db.reclamarListos(
        limite: 1,
        ahora: t0,
      )).reclamados.single;
      await db.registrarFallo(
        e,
        error: 'x',
        proximoIntento: t0.add(const Duration(days: 1)),
        agotado: true,
      );
      expect(
        (await db.obtenerTrabajo(trabajoId))!.estadoSync,
        EstadoSync.fallido,
      );

      await db.reintentarFallidos(ahora: t0);

      expect(
        (await db.reclamarListos(limite: 1, ahora: t0)).reclamados,
        hasLength(1),
      );
    },
  );

  test('emite cambios para que la UI se actualice sola', () async {
    final eventos = <void>[];
    final sub = db.cambios.listen(eventos.add);
    await db.insertarTrabajoConFotos(trabajo(), ahora: t0);
    await Future<void>.delayed(Duration.zero);
    expect(eventos, isNotEmpty);
    await sub.cancel();
  });
}
