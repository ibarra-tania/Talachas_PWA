import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:talachas/core/error/failures.dart';
import 'package:talachas/core/error/mapeo_errores.dart';
import 'package:talachas/core/error/result.dart';
import 'package:talachas/core/telemetry/telemetria.dart';
import 'package:talachas/core/theme/breakpoints.dart';

void main() {
  group('Telemetria.depurar (sin datos personales en Sentry)', () {
    test('oculta teléfonos, correos y coordenadas', () {
      final limpio = Telemetria.depurar(
        'Fallo para +52 55 1234 5678 / ana@correo.mx en 19.432608,-99.133209',
      );
      expect(limpio, isNot(contains('5678')));
      expect(limpio, isNot(contains('ana@')));
      expect(limpio, isNot(contains('19.432608')));
      expect(limpio, contains('[tel]'));
      expect(limpio, contains('[correo]'));
      expect(limpio, contains('[coord]'));
    });
  });

  group('mapearError', () {
    test('RLS → ServerFailure 42501', () {
      final f = mapearError(
        const PostgrestException(message: 'x', code: '42501'),
      );
      expect(
        f,
        isA<ServerFailure>().having((s) => s.codigo, 'codigo', '42501'),
      );
    });

    test('mensajes de negocio del SQL se traducen', () {
      final f = mapearError(
        const PostgrestException(message: 'AVAL_NO_PERMITIDO', code: 'P0001'),
      );
      expect(f.mensaje, contains('5 trabajos verificados'));
    });

    test('timeouts y sockets son NetworkFailure (reintentables)', () {
      expect(mapearError(TimeoutException('t')), isA<NetworkFailure>());
      expect(
        mapearError(Exception('SocketException: Network is unreachable')),
        isA<NetworkFailure>(),
      );
    });

    test('auth expirada → AuthFailure', () {
      expect(
        mapearError(const AuthException('jwt expired')),
        isA<AuthFailure>(),
      );
    });
  });

  group('Result', () {
    test('map conserva el fallo', () {
      const Result<int> e = Err(NetworkFailure());
      expect(e.map((v) => v * 2), isA<Err<int>>());
      expect(
        const Ok(2).map((v) => v * 2),
        isA<Ok<int>>().having((o) => o.value, 'value', 4),
      );
    });
  });

  group('ClaseTamano (diseño adaptativo)', () {
    test('móvil, tableta y escritorio', () {
      expect(ClaseTamano.de(390), ClaseTamano.compacta);
      expect(ClaseTamano.de(768), ClaseTamano.media);
      expect(ClaseTamano.de(1440), ClaseTamano.expandida);
    });
  });
}
