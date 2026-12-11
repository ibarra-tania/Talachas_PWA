import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:talachas/core/network/estado_red.dart';
import 'package:talachas/core/network/servicio_conectividad.dart';
import 'package:talachas/features/trabajos/domain/entities/reporte_sync.dart';
import 'package:talachas/features/trabajos/domain/repositories/sync_queue_repository.dart';
import 'package:talachas/features/trabajos/domain/usecases/sincronizar_pendientes.dart';
import 'package:talachas/features/trabajos/presentation/bloc/sync_bloc.dart';

class _MockRed extends Mock implements ServicioConectividad {}

class _MockCola extends Mock implements SyncQueueRepository {}

class _MockSincronizar extends Mock implements SincronizarPendientes {}

void main() {
  late _MockRed red;
  late _MockCola cola;
  late _MockSincronizar sincronizar;
  late StreamController<EstadoRed> redCtrl;
  late StreamController<int> colaCtrl;

  setUp(() {
    red = _MockRed();
    cola = _MockCola();
    sincronizar = _MockSincronizar();
    redCtrl = StreamController<EstadoRed>.broadcast();
    colaCtrl = StreamController<int>.broadcast();
    when(() => red.cambios).thenAnswer((_) => redCtrl.stream);
    when(() => red.iniciar()).thenAnswer((_) async {});
    when(() => red.actual).thenReturn(EstadoRed.sinConexion);
    when(() => cola.observarPendientes()).thenAnswer((_) => colaCtrl.stream);
    when(() => sincronizar())
        .thenAnswer((_) async => const ReporteSync(enviados: 2));
  });

  tearDown(() async {
    await redCtrl.close();
    await colaCtrl.close();
  });

  SyncBloc crear() => SyncBloc(
    red: red,
    cola: cola,
    sincronizar: sincronizar,
    intervaloReintento: const Duration(hours: 1),
    reloj: () => DateTime.utc(2026, 11, 2),
  );

  group('SyncBloc', () {
    blocTest<SyncBloc, SyncState>(
      'si la red ya estaba en línea antes de iniciar, no se queda en "sin conexión"',
      build: () {
        // El servicio ya emitió "en línea" antes de que el bloc se suscribiera
        // y no volverá a emitir porque el estado no cambia.
        when(() => red.actual).thenReturn(EstadoRed.enLinea);
        return crear();
      },
      act: (b) => b.add(const SyncIniciado()),
      wait: const Duration(milliseconds: 50),
      expect: () => [
        const SyncState(red: EstadoRed.enLinea),
        const SyncState(red: EstadoRed.enLinea, fase: FaseSync.sincronizando),
        SyncState(
          red: EstadoRed.enLinea,
          ultimoReporte: const ReporteSync(enviados: 2),
          ultimaSync: DateTime.utc(2026, 11, 2),
        ),
      ],
      // Al detectar la red ya disponible, envía lo pendiente sin esperar a un cambio de red.
      verify: (_) => verify(() => sincronizar()).called(1),
    );

    blocTest<SyncBloc, SyncState>(
      'al recuperar la señal sincroniza de inmediato (HU-04: < 30 s)',
      build: crear,
      act: (b) async {
        b.add(const SyncIniciado());
        await Future<void>.delayed(Duration.zero);
        colaCtrl.add(2);
        redCtrl.add(EstadoRed.enLinea);
      },
      wait: const Duration(milliseconds: 50),
      expect: () => [
        const SyncState(pendientes: 2),
        const SyncState(red: EstadoRed.enLinea, pendientes: 2),
        const SyncState(
          red: EstadoRed.enLinea,
          pendientes: 2,
          fase: FaseSync.sincronizando,
        ),
        SyncState(
          red: EstadoRed.enLinea,
          pendientes: 0,
          ultimoReporte: const ReporteSync(enviados: 2),
          ultimaSync: DateTime.utc(2026, 11, 2),
        ),
      ],
      verify: (_) => verify(() => sincronizar()).called(1),
    );

    blocTest<SyncBloc, SyncState>(
      'sin conexión nunca intenta sincronizar',
      build: crear,
      act: (b) async {
        b.add(const SyncIniciado());
        await Future<void>.delayed(Duration.zero);
        redCtrl.add(EstadoRed.sinConexion);
        b.add(const SyncSolicitado());
      },
      wait: const Duration(milliseconds: 50),
      verify: (b) {
        verifyNever(() => sincronizar());
        expect(b.state.red, EstadoRed.sinConexion);
      },
    );

    blocTest<SyncBloc, SyncState>(
      'reporta fallos parciales con la fase conErrores',
      build: () {
        when(() => sincronizar()).thenAnswer(
          (_) async =>
              const ReporteSync(enviados: 1, fallidos: 1, restantes: 1),
        );
        return crear();
      },
      seed: () => const SyncState(red: EstadoRed.enLinea, pendientes: 2),
      act: (b) => b.add(const SyncSolicitado()),
      verify: (b) {
        expect(b.state.fase, FaseSync.conErrores);
        expect(b.state.pendientes, 1);
      },
    );

    blocTest<SyncBloc, SyncState>(
      'una excepción inesperada no tumba el bloc',
      build: () {
        when(() => sincronizar()).thenThrow(StateError('x'));
        return crear();
      },
      seed: () => const SyncState(red: EstadoRed.enLinea),
      act: (b) => b.add(const SyncSolicitado()),
      expect: () => [
        const SyncState(red: EstadoRed.enLinea, fase: FaseSync.sincronizando),
        const SyncState(red: EstadoRed.enLinea, fase: FaseSync.conErrores),
      ],
    );
  });
}
