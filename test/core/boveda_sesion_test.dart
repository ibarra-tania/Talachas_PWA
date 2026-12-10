import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:talachas/core/security/almacen_sesion_seguro.dart';
import 'package:talachas/core/security/boveda_sesion.dart';

class _MockStorage extends Mock implements FlutterSecureStorage {}

String _sesion(DateTime expira) => jsonEncode({
  'access_token': 'jwt',
  'refresh_token': 'r',
  'expires_at': expira.millisecondsSinceEpoch ~/ 1000,
});

void main() {
  final ahora = DateTime.utc(2026, 11, 11, 12);
  late _MockStorage storage;

  setUp(() {
    storage = _MockStorage();
    when(
      () => storage.write(
        key: any(named: 'key'),
        value: any(named: 'value'),
      ),
    ).thenAnswer((_) async {});
    when(() => storage.delete(key: any(named: 'key'))).thenAnswer((_) async {});
  });

  Future<BovedaSesion> abrir(String? guardada) async {
    when(() => storage.read(key: AlmacenSesionSeguro.llave))
        .thenAnswer((_) async => guardada);
    final b = BovedaSesion(storage: storage, reloj: () => ahora);
    await b.initialize();
    return b;
  }

  group('BovedaSesion (biometría ↔ Keystore/Keychain)', () {
    test('sin sesión guardada no pide biometría', () async {
      final b = await abrir(null);
      expect(b.requiereBiometria, isFalse);
      expect(await b.hasAccessToken(), isFalse);
    });

    test('sesión vigente: Supabase la recupera sin pedir huella', () async {
      final json = _sesion(ahora.add(const Duration(minutes: 30)));
      final b = await abrir(json);
      expect(b.requiereBiometria, isFalse);
      expect(await b.accessToken(), json);
    });

    test(
      'sesión expirada: los tokens quedan retenidos hasta la huella',
      () async {
        final json = _sesion(ahora.subtract(const Duration(minutes: 1)));
        final b = await abrir(json);

        expect(b.requiereBiometria, isTrue);
        expect(
          await b.hasAccessToken(),
          isFalse,
          reason: 'Supabase arranca sin sesión',
        );
        expect(await b.accessToken(), isNull);

        expect(
          b.desbloquear(),
          json,
          reason: 'tras la huella se entrega para recoverSession',
        );
        expect(b.requiereBiometria, isFalse);
      },
    );

    test('bloquear() vuelve a exigir biometría', () async {
      final b = await abrir(_sesion(ahora.subtract(const Duration(hours: 1))));
      b
        ..desbloquear()
        ..bloquear();
      expect(b.requiereBiometria, isTrue);
    });

    test('un JSON ilegible se trata como expirado (falla cerrado)', () {
      expect(BovedaSesion.sesionExpirada('{no-es-json', ahora), isTrue);
      expect(
        BovedaSesion.sesionExpirada(jsonEncode({'access_token': 'x'}), ahora),
        isTrue,
      );
    });

    test('persistir y borrar escriben en el almacén seguro', () async {
      final b = await abrir(null);
      final nueva = _sesion(ahora.add(const Duration(hours: 1)));
      await b.persistSession(nueva);
      verify(() => storage.write(key: AlmacenSesionSeguro.llave, value: nueva))
          .called(1);
      expect(b.tieneSesion, isTrue);

      await b.removePersistedSession();
      verify(() => storage.delete(key: AlmacenSesionSeguro.llave)).called(1);
      expect(b.tieneSesion, isFalse);
    });
  });
}
