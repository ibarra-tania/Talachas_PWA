import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:talachas/core/error/result.dart';
import 'package:talachas/features/trabajos/data/datasources/local_database_service.dart';
import 'package:talachas/features/trabajos/data/datasources/trabajo_remote_datasource.dart';
import 'package:talachas/features/trabajos/data/models/trabajo_dto.dart';
import 'package:talachas/features/trabajos/data/repositories/sync_queue_repository_impl.dart';
import 'package:talachas/features/trabajos/data/repositories/trabajo_repository_impl.dart';
import 'package:talachas/features/trabajos/domain/entities/trabajo.dart';
import 'package:talachas/features/trabajos/domain/usecases/registrar_trabajo_offline.dart';
import 'package:talachas/features/trabajos/domain/usecases/sincronizar_pendientes.dart';

import '../test/helpers/fixtures.dart';

/// Servidor falso que simula "sin señal" y luego "señal recuperada",
/// y registra cada escritura para comprobar que no hay duplicados.
class _ServidorFalso extends Mock implements TrabajoRemoteDataSource {
  bool conSenal = false;
  final trabajos = <String>{};
  final fotos = <String>{};
  int escriturasTrabajo = 0;

  void _red() {
    if (!conSenal) throw Exception('SocketException: Network is unreachable');
  }

  @override
  String? get uidActual => '11111111-1111-4111-8111-111111111111';

  @override
  Future<void> subirFoto({
    required String ruta,
    required Uint8List bytes,
  }) async => _red();

  @override
  Future<void> upsertTrabajo(TrabajoDto dto) async {
    _red();
    escriturasTrabajo++;
    trabajos.add(dto.id); // ON CONFLICT DO NOTHING
  }

  @override
  Future<void> upsertFotos(List<FotoDto> dtos) async {
    _red();
    fotos.addAll(dtos.map((d) => d.id));
  }
}

/// Flujo crítico HU-04 en el dispositivo real (SQLite nativo):
/// registrar sin señal → reintentos fallidos → vuelve la señal → sincroniza
/// en una pasada y sin duplicados.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'trabajo capturado sin señal se sincroniza al volver la red sin duplicados',
    (tester) async {
      final local = await LocalDatabaseService.abrir(
        ruta: 'talachas_it_${DateTime.now().microsecondsSinceEpoch}.db',
      );
      final servidor = _ServidorFalso();
      var reloj = DateTime.now();
      final cola = SyncQueueRepositoryImpl(
        local: local,
        remoto: servidor,
        leerArchivo: (_) async => Uint8List(10),
        borrarArchivo: (_) async {},
        reloj: () => reloj,
      );
      final registrar = RegistrarTrabajoOffline(TrabajoRepositoryImpl(local));
      final sincronizar = SincronizarPendientes(cola);

      // 1. Obra sin cobertura: el registro funciona igual.
      final r = await registrar(trabajo());
      expect(r, isA<Ok<Trabajo>>());
      expect(await cola.contarPendientes(), 1);

      // 2. Intento sin señal: falla, queda en cola con backoff.
      final sinRed = await sincronizar();
      expect(sinRed.fallidos, 1);
      expect(servidor.trabajos, isEmpty);

      // 3. Vuelve la señal (y pasa el backoff): una sola pasada lo resuelve.
      servidor.conSenal = true;
      reloj = reloj.add(const Duration(minutes: 31));
      final cronometro = Stopwatch()..start();
      final conRed = await sincronizar();
      cronometro.stop();

      expect(conRed.enviados, 1);
      expect(await cola.contarPendientes(), 0);
      expect(
        cronometro.elapsed,
        lessThan(const Duration(seconds: 30)),
        reason: 'criterio HU-04',
      );
      expect(
        (await local.obtenerTrabajo(trabajoId))!.estadoSync,
        EstadoSync.sincronizado,
      );

      // 4. Un reintento extra no duplica nada.
      await sincronizar();
      expect(servidor.trabajos, {trabajoId});
      expect(servidor.escriturasTrabajo, 1);
      expect(servidor.fotos, hasLength(2));

      await local.cerrar();
    },
  );
}
