import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:talachas/features/perfil_publico/data/perfil_cache_datasource.dart';
import 'package:talachas/features/perfil_publico/data/perfil_repository_impl.dart';
import 'package:talachas/features/perfil_publico/domain/perfil_publico.dart';

class _MockRemoto extends Mock implements PerfilRemoteDataSource {}

class _MockCache extends Mock implements PerfilCacheDataSource {}

PerfilPublico _perfil({int trabajos = 3}) => PerfilPublico(
  slug: 'm-ana',
  nombre: 'Ana Maestra',
  oficio: 'plomero',
  reputacion: 4.6,
  numResenas: 5,
  trabajosVerificados: trabajos,
  numAvales: 3,
  insigniaAvalado: true,
  verificado: true,
  miembroDesde: DateTime.utc(2026, 10, 20),
  trabajos: [
    TrabajoPublico(
      id: 't1',
      titulo: 'Tinaco',
      verificadoEn: DateTime.utc(2026, 10, 30),
      fotos: const ['u'],
    ),
  ],
  resenas: [
    ResenaPublica(
      id: 'r1',
      calificacion: 5,
      fecha: DateTime.utc(2026, 10, 31),
      comentario: 'Bien',
    ),
  ],
);

void main() {
  late _MockRemoto remoto;
  late _MockCache cache;
  late PerfilRepositoryImpl repo;

  setUpAll(() => registerFallbackValue(_perfil()));

  setUp(() {
    remoto = _MockRemoto();
    cache = _MockCache();
    repo = PerfilRepositoryImpl(remoto, cache);
    when(() => cache.guardar(any())).thenAnswer((_) async {});
    when(() => cache.borrar(any())).thenAnswer((_) async {});
  });

  group('Stale-While-Revalidate', () {
    test(
      'emite la copia local al instante y luego la versión fresca',
      () async {
        when(() => cache.leer('m-ana')).thenReturn(_perfil(trabajos: 2));
        when(() => remoto.obtener('m-ana'))
            .thenAnswer((_) async => _perfil(trabajos: 3));

        final estados = await repo.observar('m-ana').toList();

        expect(estados, hasLength(2));
        expect((estados[0] as PerfilDisponible).obsoleto, isTrue);
        expect((estados[0] as PerfilDisponible).perfil.trabajosVerificados, 2);
        expect((estados[1] as PerfilDisponible).obsoleto, isFalse);
        expect((estados[1] as PerfilDisponible).perfil.trabajosVerificados, 3);
        verify(() => cache.guardar(any())).called(1);
      },
    );

    test('sin red conserva la copia local', () async {
      when(() => cache.leer('m-ana')).thenReturn(_perfil());
      when(() => remoto.obtener('m-ana')).thenThrow(Exception('offline'));

      final estados = await repo.observar('m-ana').toList();

      expect(estados.single, isA<PerfilDisponible>());
    });

    test('sin red y sin copia informa PerfilSinDatos', () async {
      when(() => cache.leer('m-ana')).thenReturn(null);
      when(() => remoto.obtener('m-ana')).thenThrow(Exception('offline'));

      expect(await repo.observar('m-ana').toList(), [isA<PerfilSinDatos>()]);
    });

    test('un perfil eliminado (HU-12) también se purga de la caché', () async {
      when(() => cache.leer('m-ana')).thenReturn(_perfil());
      when(() => remoto.obtener('m-ana')).thenAnswer((_) async => null);

      final estados = await repo.observar('m-ana').toList();

      expect(estados.last, isA<PerfilNoEncontrado>());
      verify(() => cache.borrar('m-ana')).called(1);
    });
  });

  test('toJson/fromJson es simétrico (persistencia en IndexedDB)', () {
    final p = _perfil();
    expect(PerfilPublico.fromJson(p.toJson()), p);
  });

  test(
    'sin reseñas no presume el 4.0 del promedio bayesiano: dice "Nuevo"',
    () {
      final nuevo = PerfilPublico.fromJson({
        ..._perfil().toJson(),
        'reputacion': 4.0,
        'num_resenas': 0,
      });
      expect(nuevo.reputacionVisible, 'Nuevo');
      expect(_perfil().reputacionVisible, '4.6');
    },
  );
}
