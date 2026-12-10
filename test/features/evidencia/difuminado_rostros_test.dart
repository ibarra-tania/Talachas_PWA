import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:talachas/features/evidencia/data/difuminador_rostros.dart';
import 'package:talachas/features/evidencia/data/procesador_evidencia.dart';
import 'package:talachas/features/evidencia/domain/protector_rostros.dart';

/// Tablero de ajedrez de 8 px: mucho detalle fino, fácil de medir si se borra.
ImagenPreparada _tablero(int w, int h) {
  final im = img.Image(width: w, height: h);
  for (final p in im) {
    final v = ((p.x ~/ 8) + (p.y ~/ 8)).isEven ? 255 : 0;
    p
      ..r = v
      ..g = v
      ..b = v;
  }
  return ImagenPreparada(
    rgba: im.getBytes(order: img.ChannelOrder.rgba),
    ancho: w,
    alto: h,
    escala: 1,
  );
}

/// Varianza de luminancia dentro de una zona (alta = nítido, baja = difuminado).
double _varianza(Uint8List rgba, int ancho, Rect z) {
  final valores = <int>[];
  for (var y = z.top.toInt(); y < z.bottom.toInt(); y++) {
    for (var x = z.left.toInt(); x < z.right.toInt(); x++) {
      valores.add(rgba[(y * ancho + x) * 4]);
    }
  }
  final media = valores.reduce((a, b) => a + b) / valores.length;
  return valores.map((v) => (v - media) * (v - media)).reduce((a, b) => a + b) /
      valores.length;
}

void main() {
  group('ZonasPrivadas', () {
    test(
      'escala la caja de ML Kit a la imagen preparada y añade 25 % de margen',
      () {
        // Original enderezado de 3200 px de ancho → preparado a 1600 (escala 0.5).
        final zonas = ZonasPrivadas.desdeDetecciones(
          [const Rect.fromLTWH(1000, 800, 400, 400)],
          escala: 0.5,
          ancho: 1600,
          alto: 1200,
        );
        expect(zonas.single, const Rect.fromLTRB(450, 350, 750, 650));
      },
    );

    test('recorta al borde de la imagen y descarta cajas vacías', () {
      final zonas = ZonasPrivadas.desdeDetecciones(
        [
          const Rect.fromLTWH(-50, -50, 100, 100),
          Rect.zero,
          const Rect.fromLTWH(5000, 5000, 10, 10),
        ],
        escala: 1,
        ancho: 800,
        alto: 600,
      );
      expect(zonas, hasLength(1));
      expect(zonas.single.left, 0);
      expect(zonas.single.top, 0);
    });

    test('el desenfoque crece con el tamaño del rostro (mínimo 8)', () {
      expect(ZonasPrivadas.sigmaPara(const Rect.fromLTWH(0, 0, 20, 20)), 8);
      expect(
        ZonasPrivadas.sigmaPara(const Rect.fromLTWH(0, 0, 400, 300)),
        closeTo(48, 0.001),
      );
    });
  });

  group('DifuminadorDartPuro (respaldo y referencia)', () {
    test('borra el detalle dentro de la zona y no toca el resto', () {
      final base = _tablero(320, 240);
      const zona = Rect.fromLTWH(80, 60, 120, 120);
      const fuera = Rect.fromLTWH(240, 0, 64, 64);

      final salida = DifuminadorDartPuro.difuminarSincrono(base, [zona]);

      expect(
        _varianza(salida, 320, zona),
        lessThan(_varianza(base.rgba, 320, zona) * 0.1),
        reason: 'el rostro deja de ser reconocible',
      );
      expect(
        _varianza(salida, 320, fuera),
        _varianza(base.rgba, 320, fuera),
        reason: 'el resto de la obra intacto',
      );
    });

    test('el pipeline completo acepta la imagen difuminada', () {
      final base = _tablero(640, 480);
      final privada = base.conPixeles(
        DifuminadorDartPuro.difuminarSincrono(base, [
          const Rect.fromLTWH(100, 100, 200, 200),
        ]),
      );
      final r = ProcesadorEvidencia.finalizarSincrono(
        privada,
        MarcaAgua(
          fechaLocal: DateTime(2026, 11, 11),
          ubicacionAproximada: '19.43, -99.13',
          precisionM: 8,
          idCorto: 'abc123',
        ),
      );
      expect(img.decodeJpg(r.bytes), isNotNull);
      expect(r.ancho, 640);
    });
  });

  test('DifuminadorConRespaldo usa el respaldo si la GPU falla', () async {
    final base = _tablero(64, 64);
    final r = await const DifuminadorConRespaldo(principal: _Falla())
        .difuminar(base, [const Rect.fromLTWH(0, 0, 32, 32)]);
    expect(r, isNot(equals(base.rgba)));
  });

  test('prepararSincrono endereza, limita a 1600 px y reporta la escala', () {
    final grande = img.encodeJpg(img.Image(width: 3200, height: 2400));
    final p = ProcesadorEvidencia.prepararSincrono(grande);
    expect(p.ancho, 1600);
    expect(p.escala, 0.5);
    expect(p.rgba.length, 1600 * 1200 * 4);
  });
}

class _Falla implements Difuminador {
  const _Falla();

  @override
  Future<Uint8List> difuminar(ImagenPreparada imagen, List<Rect> zonas) =>
      throw StateError('sin GPU');
}
