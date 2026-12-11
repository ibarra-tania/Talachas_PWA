import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:talachas/features/contacto/contacto_repository.dart';
import 'package:talachas/features/perfil_publico/domain/perfil_publico.dart';
import 'package:talachas/features/perfil_publico/presentation/directorio_cubit.dart';

class _MockRepo extends Mock implements PerfilRepository {}

PerfilPublico _p(String slug) => PerfilPublico(
  slug: slug,
  nombre: 'Maestro $slug',
  reputacion: 4,
  numResenas: 0,
  trabajosVerificados: 1,
  numAvales: 0,
  insigniaAvalado: false,
  verificado: true,
  miembroDesde: DateTime.utc(2026, 10, 20),
);

void main() {
  late _MockRepo repo;
  final pagina = List.generate(DirectorioCubit.porPagina, (i) => _p('m-$i'));

  setUp(() => repo = _MockRepo());

  group('DirectorioCubit (búsqueda pública sin registro)', () {
    blocTest<DirectorioCubit, DirectorioState>(
      'muestra esqueletos y luego resultados; una página llena implica que hay más',
      build: () {
        when(() => repo.buscar(oficio: 'plomero', colonia: 'Centro', pagina: 0))
            .thenAnswer((_) async => pagina);
        return DirectorioCubit(repo);
      },
      act: (c) => c.buscar(oficio: 'plomero', colonia: ' Centro '),
      expect: () => [
        const DirectorioState(oficio: 'plomero', colonia: 'Centro'),
        DirectorioState(
          oficio: 'plomero',
          colonia: 'Centro',
          maestros: pagina,
          cargando: false,
        ),
      ],
    );

    blocTest<DirectorioCubit, DirectorioState>(
      'scroll infinito: agrega la siguiente página y detecta el final',
      build: () {
        when(() => repo.buscar(oficio: null, colonia: '', pagina: 0))
            .thenAnswer((_) async => pagina);
        when(() => repo.buscar(oficio: null, colonia: '', pagina: 1))
            .thenAnswer((_) async => [_p('ultimo')]);
        return DirectorioCubit(repo);
      },
      act: (c) async {
        await c.buscar();
        await c.masResultados();
        await c.masResultados(); // ya no hay más: no consulta
      },
      verify: (c) {
        expect(c.state.maestros, hasLength(DirectorioCubit.porPagina + 1));
        expect(c.state.hayMas, isFalse);
        verify(() => repo.buscar(oficio: null, colonia: '', pagina: 1))
            .called(1);
      },
    );

    blocTest<DirectorioCubit, DirectorioState>(
      'una respuesta tardía de la búsqueda anterior se descarta',
      build: () {
        final lenta = Completer<List<PerfilPublico>>();
        when(() => repo.buscar(oficio: 'pintor', colonia: '', pagina: 0))
            .thenAnswer((_) => lenta.future);
        when(() => repo.buscar(oficio: 'plomero', colonia: '', pagina: 0))
            .thenAnswer((_) async {
              lenta.complete([_p('pintor-viejo')]);
              return [_p('plomero-nuevo')];
            });
        return DirectorioCubit(repo);
      },
      act: (c) async {
        unawaited(c.buscar(oficio: 'pintor'));
        await c.buscar(oficio: 'plomero');
        await Future<void>.delayed(Duration.zero);
      },
      verify: (c) => expect(c.state.maestros.single.slug, 'plomero-nuevo'),
    );

    blocTest<DirectorioCubit, DirectorioState>(
      'sin red informa sinConexion',
      build: () {
        when(() => repo.buscar(oficio: null, colonia: '', pagina: 0))
            .thenThrow(Exception('offline'));
        return DirectorioCubit(repo);
      },
      act: (c) => c.buscar(),
      verify: (c) {
        expect(c.state.sinConexion, isTrue);
        expect(c.state.cargando, isFalse);
      },
    );
  });

  group('SolicitudCotizacion (contacto sin cuenta)', () {
    SolicitudCotizacion s({
      String contacto = '55 1234 5678',
      String desc = 'Se gotea el tinaco',
      bool aviso = true,
    }) => SolicitudCotizacion(
      slug: 'm-ana',
      nombre: 'Luis',
      contacto: contacto,
      descripcion: desc,
      aceptaAviso: aviso,
    );

    test('acepta teléfono o correo', () {
      expect(s().validar(), isNull);
      expect(s(contacto: 'luis@correo.mx').validar(), isNull);
    });

    test(
      'rechaza contacto inválido, descripción corta y aviso no aceptado',
      () {
        expect(s(contacto: 'abc').validar()?.codigo, 'CONTACTO');
        expect(s(desc: 'corto').validar()?.codigo, 'DESCRIPCION');
        expect(s(aviso: false).validar()?.codigo, 'AVISO');
      },
    );

    test('el JSON coincide con el contrato de la Edge Function', () {
      final j = s().toJson();
      expect(
        j.keys,
        containsAll([
          'slug',
          'nombre',
          'contacto',
          'descripcion',
          'colonia',
          'acepta_aviso',
          'sitio_web',
        ]),
      );
      expect(j['colonia'], isNull);
      expect(j['sitio_web'], '');
    });
  });

  test(
    'PerfilPublico conserva aceptaWhatsapp en la caché y expone etiquetas Hero',
    () {
      final p = PerfilPublico.fromJson({
        ..._p('m-ana').toJson(),
        'acepta_whatsapp': true,
      });
      expect(p.aceptaWhatsapp, isTrue);
      expect(PerfilPublico.fromJson(p.toJson()), p);
      expect(p.heroAvatar, isNot(p.heroNombre));
    },
  );
}
