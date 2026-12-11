import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:talachas/features/evidencia/data/procesador_evidencia.dart';
import 'package:talachas/features/trabajos/domain/entities/foto_evidencia.dart';

/// Imagen de ruido aleatorio: el peor caso para JPEG (casi no se comprime).
Uint8List _ruido(int w, int h) {
  final r = Random(42);
  final im = img.Image(width: w, height: h);
  for (final p in im) {
    p
      ..r = r.nextInt(256)
      ..g = r.nextInt(256)
      ..b = r.nextInt(256);
  }
  return img.encodeJpg(im, quality: 95);
}

/// Degradado horizontal (determinista para el dHash).
img.Image _degradado({bool invertido = false}) {
  final im = img.Image(width: 640, height: 480);
  for (final p in im) {
    final v = (p.x * 255 ~/ 639);
    final c = invertido ? 255 - v : v;
    p
      ..r = c
      ..g = c
      ..b = c;
  }
  return im;
}

void main() {
  final marca = MarcaAgua(
    fechaLocal: DateTime(2026, 11, 2, 14, 35, 12),
    ubicacionAproximada: '19.43, -99.13',
    precisionM: 7.6,
    idCorto: '3f9a2c',
  );

  group('ProcesadorEvidencia (HU-03)', () {
    late EvidenciaProcesada r;

    setUpAll(() {
      r = ProcesadorEvidencia.procesarSincrono(_ruido(2400, 1800), marca);
    });

    test('comprime por debajo de 500 KB incluso en el peor caso', () {
      expect(
        r.bytes.length,
        lessThanOrEqualTo(FotoEvidencia.tamanoMaximoBytes),
      );
    });

    test('redimensiona al lado máximo conservando proporción', () {
      expect(max(r.ancho, r.alto), lessThanOrEqualTo(1600));
      expect(r.ancho / r.alto, closeTo(4 / 3, 0.02));
    });

    test('el resultado es un JPEG válido sin bloque EXIF (sin GPS ni modelo de teléfono)', () {
      expect(img.decodeJpg(r.bytes), isNotNull);
      final exif = String.fromCharCodes(r.bytes.take(4096));
      expect(exif.contains('Exif'), isFalse);
    });

    test('genera huellas con el formato que exige la base de datos', () {
      expect(r.sha256, matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(r.phashHex, matches(RegExp(r'^[0-9a-f]{16}$')));
    });

    test('rechaza bytes que no son imagen', () {
      expect(
        () => ProcesadorEvidencia.procesarSincrono(
          Uint8List.fromList([1, 2, 3]),
          marca,
        ),
        throwsFormatException,
      );
    });

    test('la marca de agua es ASCII y no contiene la coordenada exacta', () {
      for (final l in marca.lineas) {
        expect(l.codeUnits.every((c) => c < 128), isTrue, reason: l);
      }
      expect(marca.lineas.join(), isNot(contains('19.4326')));
    });
  });

  group('dHash (HU-10, fotos reutilizadas)', () {
    test(
      'la misma foto recomprimida y reescalada se reconoce (distancia ≤ 6)',
      () {
        final original = _degradado();
        final copia = img.decodeJpg(
          img.encodeJpg(img.copyResize(original, width: 320), quality: 40),
        )!;
        final d = ProcesadorEvidencia.distanciaHamming(
          ProcesadorEvidencia.dHash(original),
          ProcesadorEvidencia.dHash(copia),
        );
        expect(d, lessThanOrEqualTo(6));
      },
    );

    test('fotos distintas quedan lejos', () {
      final d = ProcesadorEvidencia.distanciaHamming(
        ProcesadorEvidencia.dHash(_degradado()),
        ProcesadorEvidencia.dHash(_degradado(invertido: true)),
      );
      expect(d, greaterThan(32));
    });

    test('distanciaHamming cuenta bits distintos', () {
      expect(
        ProcesadorEvidencia.distanciaHamming(
          '0000000000000000',
          '000000000000000f',
        ),
        4,
      );
      expect(
        ProcesadorEvidencia.distanciaHamming(
          'ffffffffffffffff',
          '0000000000000000',
        ),
        64,
      );
    });
  });
}
