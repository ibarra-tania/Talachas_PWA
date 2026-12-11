import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:talachas/core/error/failures.dart';
import 'package:talachas/core/error/result.dart';
import 'package:talachas/core/platform/puente_web_stub.dart';
import 'package:talachas/features/cuenta/data/cuenta_repository.dart';

class _MockSupabaseClient extends Mock implements SupabaseClient {}

class _MockGoTrueClient extends Mock implements GoTrueClient {}

void main() {
  group('EstadoPermisoPush y PuenteWeb stub', () {
    test('mapea valores de Notification.permission', () {
      expect(EstadoPermisoPush.desdeJs('granted'), EstadoPermisoPush.concedido);
      expect(EstadoPermisoPush.desdeJs('denied'), EstadoPermisoPush.denegado);
      expect(EstadoPermisoPush.desdeJs('default'), EstadoPermisoPush.pendiente);
      expect(EstadoPermisoPush.desdeJs('no_soportado'), EstadoPermisoPush.noSoportado);
      expect(EstadoPermisoPush.desdeJs(null), EstadoPermisoPush.noSoportado);
    });

    test('stub móvil responde de forma segura sin lanzar excepciones', () async {
      final puente = crearPuenteWeb();
      expect(puente.estadoPermisoPush, EstadoPermisoPush.noSoportado);
      expect(await puente.suscribirPush('clave'), isNull);
      expect(await puente.desuscribirPush(), isNull);
      await puente.aplicarActualizacionSw();
    });
  });

  group('CuentaRepository Web Push', () {
    late _MockSupabaseClient client;
    late _MockGoTrueClient auth;
    late CuentaRepository repo;

    setUp(() {
      client = _MockSupabaseClient();
      auth = _MockGoTrueClient();
      when(() => client.auth).thenReturn(auth);
      when(() => auth.currentUser).thenReturn(null);
      repo = CuentaRepository(client);
    });

    test('guardarSuscripcionPush sin sesión devuelve Err(AuthFailure)', () async {
      final r = await repo.guardarSuscripcionPush(endpoint: 'https://push.example/1', p256dh: 'p256', auth: 'auth');
      expect(r, isA<Err<void>>());
      expect((r as Err<void>).failure, isA<AuthFailure>());
    });

    test('eliminarSuscripcionPush sin sesión devuelve Err(AuthFailure)', () async {
      final r = await repo.eliminarSuscripcionPush('https://push.example/1');
      expect(r, isA<Err<void>>());
      expect((r as Err<void>).failure, isA<AuthFailure>());
    });
  });
}
