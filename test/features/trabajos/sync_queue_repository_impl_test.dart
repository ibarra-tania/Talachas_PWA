import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:talachas/features/trabajos/data/datasources/local_database_service.dart';
import 'package:talachas/features/trabajos/data/datasources/trabajo_remote_datasource.dart';
import 'package:talachas/features/trabajos/data/models/trabajo_dto.dart';
import 'package:talachas/features/trabajos/data/repositories/sync_queue_repository_impl.dart';

import '../../helpers/fixtures.dart';

class _MockLocal extends Mock implements LocalDatabaseService {}

class _MockRemoto extends Mock implements TrabajoRemoteDataSource {}

void main() {
  const uid = '11111111-1111-4111-8111-111111111111';
  const elemento = ElementoCola(
    id: 7,
    entidad: 'trabajo',
    entidadId: trabajoId,
    intentos: 0,
  );
  final ahora = DateTime.utc(2026, 11, 2, 12);

  late _MockLocal local;
  late _MockRemoto remoto;
  late List<String> borrados;
  late SyncQueueRepositoryImpl repo;

  setUpAll(() {
    registerFallbackValue(elemento);
    registerFallbackValue(DateTime(2026));
    registerFallbackValue(Uint8List(0));
    registerFallbackValue(TrabajoDto.fromEntity(trabajo(), trabajadorId: uid));
    registerFallbackValue(<FotoDto>[]);
    registerFallbackValue(<ElementoCola>[]);
  });

  setUp(() {
    local = _MockLocal();
    remoto = _MockRemoto();
    borrados = [];
    repo = SyncQueueRepositoryImpl(
      local: local,
      remoto: remoto,
      leerArchivo: (_) async => Uint8List.fromList([1, 2, 3]),
      borrarArchivo: (r) async => borrados.add(r),
      reloj: () => ahora,
      azar: Random(1),
    );

    when(() => remoto.uidActual).thenReturn(uid);
    when(
      () => local.reclamarListos(
        limite: any(named: 'limite'),
        ahora: any(named: 'ahora'),
      ),
    ).thenAnswer((_) async => (reclamados: [elemento], omitidos: 0));
    when(() => local.obtenerTrabajo(trabajoId)).thenAnswer(
      (_) async => trabajo(
        fotos: [
          foto(id: 'f-antes', subida: true), // ya subida en un intento previo
          foto(id: 'f-despues'),
        ],
      ),
    );
    when(() => local.contarPendientes()).thenAnswer((_) async => 0);
    when(() => local.marcarFotoSubida(any())).thenAnswer((_) async {});
    when(() => local.completar(any())).thenAnswer((_) async {});
    when(() => local.liberar(any())).thenAnswer((_) async {});
    when(
      () => local.registrarFallo(
        any(),
        error: any(named: 'error'),
        proximoIntento: any(named: 'proximoIntento'),
        agotado: any(named: 'agotado'),
      ),
    ).thenAnswer((_) async {});
    when(
      () => remoto.subirFoto(
        ruta: any(named: 'ruta'),
        bytes: any(named: 'bytes'),
      ),
    ).thenAnswer((_) async {});
    when(() => remoto.upsertTrabajo(any())).thenAnswer((_) async {});
    when(() => remoto.upsertFotos(any())).thenAnswer((_) async {});
  });

  group('SyncQueueRepositoryImpl (HU-04)', () {
    test('sin sesión no reclama nada y reporta los pendientes', () async {
      when(() => remoto.uidActual).thenReturn(null);
      when(() => local.contarPendientes()).thenAnswer((_) async => 3);

      final r = await repo.procesarCola();

      expect(r.restantes, 3);
      verifyNever(
        () => local.reclamarListos(
          limite: any(named: 'limite'),
          ahora: any(named: 'ahora'),
        ),
      );
    });

    test('envía en orden idempotente: fotos pendientes → trabajo → filas de fotos → completar', () async {
      final r = await repo.procesarCola();

      expect(r.enviados, 1);
      expect(r.fallidos, 0);
      // Solo la foto no subida viaja a Storage, con ruta determinista.
      verify(
        () => remoto.subirFoto(
          ruta: '$uid/$trabajoId/f-despues.jpg',
          bytes: any(named: 'bytes'),
        ),
      ).called(1);
      verifyNever(
        () => remoto.subirFoto(
          ruta: '$uid/$trabajoId/f-antes.jpg',
          bytes: any(named: 'bytes'),
        ),
      );
      verifyInOrder([
        () => local.marcarFotoSubida('f-despues'),
        () => remoto.upsertTrabajo(
          any(
            that: isA<TrabajoDto>().having((d) => d.trabajadorId, 'uid', uid),
          ),
        ),
        () => remoto.upsertFotos(any(that: hasLength(2))),
        () => local.completar(elemento),
      ]);
      expect(
        borrados,
        hasLength(2),
        reason: 'libera espacio borrando los JPEG locales',
      );
    });

    test('error de red: programa reintento con backoff y libera el resto sin contar intento', () async {
      const otro = ElementoCola(
        id: 8,
        entidad: 'trabajo',
        entidadId: 'otro',
        intentos: 0,
      );
      when(
        () => local.reclamarListos(
          limite: any(named: 'limite'),
          ahora: any(named: 'ahora'),
        ),
      ).thenAnswer((_) async => (reclamados: [elemento, otro], omitidos: 0));
      when(() => remoto.upsertTrabajo(any()))
          .thenThrow(Exception('SocketException: Failed host lookup'));
      when(() => local.contarPendientes()).thenAnswer((_) async => 2);

      final r = await repo.procesarCola();

      expect(r.fallidos, 1);
      expect(r.restantes, 2);
      final proximo =
          verify(
                () => local.registrarFallo(
                  elemento,
                  error: any(named: 'error'),
                  proximoIntento: captureAny(named: 'proximoIntento'),
                  agotado: false,
                ),
              ).captured.single
              as DateTime;
      expect(proximo.isAfter(ahora), isTrue);
      verify(() => local.liberar([otro])).called(1);
      verifyNever(() => local.completar(any()));
    });

    test('al agotar los intentos el trabajo queda como fallido', () async {
      const viejo = ElementoCola(
        id: 7,
        entidad: 'trabajo',
        entidadId: trabajoId,
        intentos: 9,
      );
      when(
        () => local.reclamarListos(
          limite: any(named: 'limite'),
          ahora: any(named: 'ahora'),
        ),
      ).thenAnswer((_) async => (reclamados: [viejo], omitidos: 0));
      when(() => remoto.upsertTrabajo(any()))
          .thenThrow(const PostgrestException(message: 'boom', code: '500'));

      await repo.procesarCola();

      verify(
        () => local.registrarFallo(
          viejo,
          error: any(named: 'error'),
          proximoIntento: any(named: 'proximoIntento'),
          agotado: true,
        ),
      ).called(1);
    });

    test(
      'un rechazo de RLS (42501) es permanente: no se reintenta en bucle',
      () async {
        when(() => remoto.upsertTrabajo(any()))
            .thenThrow(const PostgrestException(message: 'rls', code: '42501'));

        await repo.procesarCola();

        verify(
          () => local.registrarFallo(
            elemento,
            error: any(named: 'error'),
            proximoIntento: any(named: 'proximoIntento'),
            agotado: true,
          ),
        ).called(1);
      },
    );

    test(
      'un elemento huérfano (sin trabajo local) se retira de la cola',
      () async {
        when(() => local.obtenerTrabajo(trabajoId))
            .thenAnswer((_) async => null);

        final r = await repo.procesarCola();

        expect(r.enviados, 1);
        verify(() => local.completar(elemento)).called(1);
        verifyNever(() => remoto.upsertTrabajo(any()));
      },
    );

    test('dos llamadas simultáneas comparten la misma pasada', () async {
      final bloqueo = Completer<void>();
      when(() => remoto.upsertTrabajo(any())).thenAnswer((_) => bloqueo.future);

      final a = repo.procesarCola();
      final b = repo.procesarCola();
      bloqueo.complete();
      await Future.wait([a, b]);

      verify(
        () => local.reclamarListos(
          limite: any(named: 'limite'),
          ahora: any(named: 'ahora'),
        ),
      ).called(1);
    });
  });

  group('calcularBackoff', () {
    test('siempre entre 5 s y 30 min, con techo exponencial', () {
      for (var n = 1; n <= 20; n++) {
        final d = repo.calcularBackoff(n);
        expect(d.inSeconds, inInclusiveRange(5, 30 * 60));
        expect(
          d.inSeconds,
          lessThanOrEqualTo(max(5, 5 * pow(2, n - 1).toInt())),
        );
      }
    });
  });
}
