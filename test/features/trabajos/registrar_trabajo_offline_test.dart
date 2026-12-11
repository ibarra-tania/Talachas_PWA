import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:talachas/core/error/failures.dart';
import 'package:talachas/core/error/result.dart';
import 'package:talachas/features/trabajos/domain/entities/foto_evidencia.dart';
import 'package:talachas/features/trabajos/domain/entities/trabajo.dart';
import 'package:talachas/features/trabajos/domain/repositories/trabajo_repository.dart';
import 'package:talachas/features/trabajos/domain/usecases/registrar_trabajo_offline.dart';

import '../../helpers/fixtures.dart';

class _MockRepo extends Mock implements TrabajoRepository {}

void main() {
  late _MockRepo repo;
  late RegistrarTrabajoOffline registrar;

  setUpAll(() => registerFallbackValue(trabajo()));

  setUp(() {
    repo = _MockRepo();
    registrar = RegistrarTrabajoOffline(repo, precisionMaximaM: 50);
    when(() => repo.registrarOffline(any()))
        .thenAnswer((i) async => Ok(i.positionalArguments.first as Trabajo));
  });

  String? codigo(Result<Trabajo> r) => switch (r) {
    Err(failure: ValidationFailure(:final codigo)) => codigo,
    _ => null,
  };

  group('RegistrarTrabajoOffline (HU-03/HU-04)', () {
    test('guarda un trabajo válido en el repositorio offline', () async {
      final r = await registrar(trabajo());
      expect(r.isOk, isTrue);
      verify(() => repo.registrarOffline(any())).called(1);
    });

    final casos = <String, (Trabajo, String)>{
      'título demasiado corto': (trabajo(titulo: ' a '), 'TITULO'),
      'sin fotos': (trabajo(fotos: const []), 'SIN_FOTOS'),
      'más de 9 fotos': (
        trabajo(fotos: List.generate(10, (i) => foto(id: 'f$i'))),
        'DEMASIADAS_FOTOS',
      ),
      'sin foto de "después"': (
        trabajo(fotos: [foto(etapa: EtapaFoto.antes)]),
        'SIN_DESPUES',
      ),
      'foto de otro trabajo': (
        trabajo(fotos: [foto(trabajo: 'otro')]),
        'FOTO_AJENA',
      ),
      'foto mayor a 500 KB': (
        trabajo(fotos: [foto(tamano: 512001)]),
        'FOTO_PESADA',
      ),
      'GPS impreciso': (
        trabajo(fotos: [foto(precision: 120)]),
        'GPS_IMPRECISO',
      ),
    };

    for (final MapEntry(key: nombre, value: (t, esperado)) in casos.entries) {
      test('rechaza: $nombre', () async {
        final r = await registrar(t);
        expect(codigo(r), esperado);
        verifyNever(() => repo.registrarOffline(any()));
      });
    }

    test('acepta exactamente 500 KB (límite inclusivo)', () async {
      final r = await registrar(
        trabajo(fotos: [foto(tamano: FotoEvidencia.tamanoMaximoBytes)]),
      );
      expect(r.isOk, isTrue);
    });

    test('propaga el fallo del almacenamiento local', () async {
      when(() => repo.registrarOffline(any()))
          .thenAnswer((_) async => const Err(CacheFailure()));
      final r = await registrar(trabajo());
      expect(r, isA<Err<Trabajo>>());
    });
  });
}
