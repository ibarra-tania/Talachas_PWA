import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:talachas/core/error/failures.dart';
import 'package:talachas/core/error/result.dart';
import 'package:talachas/features/confirmacion/domain/entities/confirmacion_qr.dart';
import 'package:talachas/features/confirmacion/domain/repositories/confirmacion_repository.dart';
import 'package:talachas/features/confirmacion/domain/usecases/casos_confirmacion.dart';
import 'package:talachas/features/confirmacion/presentation/cubit/confirmar_servicio_cubit.dart';
import 'package:talachas/features/confirmacion/presentation/cubit/qr_confirmacion_cubit.dart';

import '../../helpers/fixtures.dart';

class _MockRepo extends Mock implements ConfirmacionRepository {}

void main() {
  // Haptics usa un platform channel: requiere el binding de pruebas.
  TestWidgetsFlutterBinding.ensureInitialized();

  late _MockRepo repo;
  final ahora = DateTime.utc(2026, 11, 2, 12);
  final qr = ConfirmacionQr(
    trabajoId: trabajoId,
    token: '0123456789abcdef0123456789abcdef',
    otp: '482913',
    expiraEn: ahora.add(const Duration(hours: 48)),
  );

  setUp(() => repo = _MockRepo());

  group('ConfirmacionQr', () {
    test('codifica la URL pública del contrato /confirmar/<token>', () {
      expect(
        qr.enlace('https://talachas.app').toString(),
        'https://talachas.app/confirmar/${qr.token}',
      );
    });

    test('vigencia de 48 h y caducidad', () {
      expect(qr.restante(ahora), const Duration(hours: 48));
      expect(qr.expirada(ahora.add(const Duration(hours: 48))), isTrue);
      expect(qr.restante(ahora.add(const Duration(days: 3))), Duration.zero);
    });

    test('mapea todos los estados del backend', () {
      expect(
        ResultadoConfirmacion.desdeApi('confirmado'),
        ResultadoConfirmacion.confirmado,
      );
      expect(ResultadoConfirmacion.desdeApi('ya_confirmado').exitoso, isTrue);
      expect(ResultadoConfirmacion.desdeApi('expirado').exitoso, isFalse);
      expect(
        ResultadoConfirmacion.desdeApi('cualquier-cosa'),
        ResultadoConfirmacion.invalido,
      );
    });
  });

  group('ConfirmarServicio', () {
    test('un token malformado no llega a la red', () async {
      final r = await ConfirmarServicio(repo).conToken('../../etc/passwd');
      expect(
        (r as Ok<RespuestaConfirmacion>).value.resultado,
        ResultadoConfirmacion.invalido,
      );
      verifyZeroInteractions(repo);
    });

    test(
      'normaliza el token (espacios y mayúsculas) antes de enviarlo',
      () async {
        when(() => repo.confirmarConToken(qr.token)).thenAnswer(
          (_) async => const Ok(
            RespuestaConfirmacion(
              ResultadoConfirmacion.confirmado,
              trabajoId: trabajoId,
            ),
          ),
        );
        final r = await ConfirmarServicio(repo)
            .conToken('  ${qr.token.toUpperCase()} ');
        expect(r.isOk, isTrue);
        verify(() => repo.confirmarConToken(qr.token)).called(1);
      },
    );

    test('el OTP debe tener 6 dígitos', () async {
      final r = await ConfirmarServicio(repo)
          .conOtp(slug: 'm-ana', otp: '12a45');
      expect((r as Err).failure, isA<ValidationFailure>());
    });

    test('acepta OTP con espacio visual ("482 913")', () async {
      when(() => repo.confirmarConOtp(slug: 'm-ana', otp: '482913')).thenAnswer(
        (_) async =>
            const Ok(RespuestaConfirmacion(ResultadoConfirmacion.confirmado)),
      );
      await ConfirmarServicio(repo).conOtp(slug: 'm-ana', otp: '482 913');
      verify(() => repo.confirmarConOtp(slug: 'm-ana', otp: '482913'))
          .called(1);
    });
  });

  group('GenerarQrConfirmacion y PublicarResena', () {
    test('rechaza ids que no son UUID', () async {
      final r = await GenerarQrConfirmacion(repo)('1 OR 1=1');
      expect(r, isA<Err<ConfirmacionQr>>());
      verifyZeroInteractions(repo);
    });

    test('la reseña exige 1–5 estrellas', () async {
      final r = await PublicarResena(repo)(
        trabajoId: trabajoId,
        calificacion: 6,
      );
      expect(r, isA<Err<void>>());
      verifyZeroInteractions(repo);
    });
  });

  group('QrConfirmacionCubit', () {
    late StreamController<DateTime> realtime;

    setUp(() {
      realtime = StreamController<DateTime>();
      when(() => repo.generar(trabajoId)).thenAnswer((_) async => Ok(qr));
      when(() => repo.observarConfirmacion(trabajoId))
          .thenAnswer((_) => realtime.stream);
    });

    // Sin await: si nadie escuchó el stream (camino de error), close() nunca completa.
    tearDown(() => unawaited(realtime.close()));

    blocTest<QrConfirmacionCubit, QrState>(
      'muestra el QR y celebra la confirmación en tiempo real',
      build: () => QrConfirmacionCubit(
        generar: GenerarQrConfirmacion(repo),
        repo: repo,
        reloj: () => ahora,
      ),
      act: (c) async {
        await c.iniciar(trabajoId);
        realtime.add(ahora.add(const Duration(minutes: 3)));
      },
      expect: () => [
        const QrCargando(),
        QrListo(qr, const Duration(hours: 48)),
        QrConfirmado(ahora.add(const Duration(minutes: 3))),
      ],
    );

    blocTest<QrConfirmacionCubit, QrState>(
      'si el trabajo aún no está en la nube muestra el error',
      build: () {
        when(() => repo.generar(trabajoId)).thenAnswer(
          (_) async => const Err(
            ServerFailure(
              'No tienes permiso para esta acción.',
              codigo: '42501',
            ),
          ),
        );
        return QrConfirmacionCubit(
          generar: GenerarQrConfirmacion(repo),
          repo: repo,
          reloj: () => ahora,
        );
      },
      act: (c) => c.iniciar(trabajoId),
      expect: () => [const QrCargando(), isA<QrError>()],
    );
  });

  group('ConfirmarServicioCubit', () {
    blocTest<ConfirmarServicioCubit, ConfirmarState>(
      'confirma y luego permite reseñar el mismo trabajo',
      build: () {
        when(() => repo.confirmarConToken(qr.token)).thenAnswer(
          (_) async => const Ok(
            RespuestaConfirmacion(
              ResultadoConfirmacion.confirmado,
              trabajoId: trabajoId,
            ),
          ),
        );
        when(
          () => repo.publicarResena(
            trabajoId: trabajoId,
            calificacion: 5,
            comentario: 'Excelente',
          ),
        ).thenAnswer((_) async => const Ok(null));
        return ConfirmarServicioCubit(
          confirmar: ConfirmarServicio(repo),
          resenar: PublicarResena(repo),
        );
      },
      act: (c) async {
        await c.conToken(qr.token);
        await c.resenar(estrellas: 5, comentario: 'Excelente');
      },
      expect: () => [
        const ConfirmarState(fase: FaseConfirmar.enviando),
        const ConfirmarState(
          fase: FaseConfirmar.resuelto,
          respuesta: RespuestaConfirmacion(
            ResultadoConfirmacion.confirmado,
            trabajoId: trabajoId,
          ),
        ),
        const ConfirmarState(
          fase: FaseConfirmar.resenado,
          respuesta: RespuestaConfirmacion(
            ResultadoConfirmacion.confirmado,
            trabajoId: trabajoId,
          ),
        ),
      ],
    );

    blocTest<ConfirmarServicioCubit, ConfirmarState>(
      'un QR ya usado por otro no habilita la reseña',
      build: () {
        when(() => repo.confirmarConToken(qr.token)).thenAnswer(
          (_) async => const Ok(
            RespuestaConfirmacion(
              ResultadoConfirmacion.usado,
              trabajoId: trabajoId,
            ),
          ),
        );
        return ConfirmarServicioCubit(
          confirmar: ConfirmarServicio(repo),
          resenar: PublicarResena(repo),
        );
      },
      act: (c) async {
        await c.conToken(qr.token);
        await c.resenar(estrellas: 5);
      },
      verify: (c) {
        expect(c.state.puedeResenar, isFalse);
        verifyNever(
          () => repo.publicarResena(
            trabajoId: any(named: 'trabajoId'),
            calificacion: any(named: 'calificacion'),
            comentario: any(named: 'comentario'),
          ),
        );
      },
    );
  });
}
