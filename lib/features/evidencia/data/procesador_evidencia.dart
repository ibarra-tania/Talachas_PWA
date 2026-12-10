import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import '../../trabajos/domain/entities/foto_evidencia.dart';

/// Texto que se estampa en la foto.
///
/// Solo ASCII (las fuentes bitmap de `package:image` no tienen acentos) y
/// nunca la coordenada exacta: la foto puede publicarse, la ubicación precisa no.
class MarcaAgua {
  /// Crea la marca de agua.
  const MarcaAgua({
    required this.fechaLocal,
    required this.ubicacionAproximada,
    required this.precisionM,
    required this.idCorto,
  });

  /// Fecha y hora local de la toma.
  final DateTime fechaLocal;

  /// Coordenadas redondeadas a 2 decimales (~1 km).
  final String ubicacionAproximada;

  /// Precisión GPS en metros.
  final double precisionM;

  /// Primeros caracteres del id de la foto (trazabilidad visual).
  final String idCorto;

  /// Líneas a dibujar.
  List<String> get lineas {
    String dos(int n) => n.toString().padLeft(2, '0');
    final f = fechaLocal;
    return [
      'TALACHAS | EVIDENCIA EN OBRA',
      '${f.year}-${dos(f.month)}-${dos(f.day)} ${dos(f.hour)}:${dos(f.minute)}:${dos(f.second)}',
      '~$ubicacionAproximada  +/-${precisionM.round()}m  ID ${idCorto.toUpperCase()}',
    ];
  }
}

/// Resultado de procesar una captura.
class EvidenciaProcesada {
  /// Crea el resultado.
  const EvidenciaProcesada({
    required this.bytes,
    required this.sha256,
    required this.phashHex,
    required this.ancho,
    required this.alto,
  });

  /// JPEG final sin EXIF y ≤ 500 KB.
  final Uint8List bytes;

  /// SHA-256 hexadecimal del JPEG final.
  final String sha256;

  /// dHash de 64 bits (16 hex) calculado ANTES de estampar.
  final String phashHex;

  /// Ancho final en píxeles.
  final int ancho;

  /// Alto final en píxeles.
  final int alto;
}

/// Píxeles RGBA enderezados y redimensionados, listos para difuminar rostros.
class ImagenPreparada {
  /// Crea la imagen.
  const ImagenPreparada({
    required this.rgba,
    required this.ancho,
    required this.alto,
    required this.escala,
  });

  /// Píxeles RGBA de 8 bits (ancho × alto × 4 bytes).
  final Uint8List rgba;

  /// Ancho en píxeles.
  final int ancho;

  /// Alto en píxeles.
  final int alto;

  /// Factor aplicado respecto a la foto original enderezada (≤ 1).
  final double escala;

  /// Copia con otros píxeles (resultado del difuminado).
  ImagenPreparada conPixeles(Uint8List nuevos) =>
      ImagenPreparada(rgba: nuevos, ancho: ancho, alto: alto, escala: escala);

  /// Vista como `img.Image` (sin copiar el búfer).
  img.Image aImagen() => img.Image.fromBytes(
    width: ancho,
    height: alto,
    bytes: rgba.buffer,
    bytesOffset: rgba.offsetInBytes,
    numChannels: 4,
    order: img.ChannelOrder.rgba,
  );
}

/// Pipeline de evidencia: orientación → redimensión → difuminado de rostros → borrado de EXIF →
/// hash perceptual → marca de agua → compresión adaptativa ≤ 500 KB.
///
/// Corre en un isolate con [compute] para no congelar la UI (una foto de
/// 12 MP tarda ~1 s en gama media).
class ProcesadorEvidencia {
  /// Crea el procesador.
  const ProcesadorEvidencia({
    this.ladoMaximo = 1600,
    this.tamanoMaximo = FotoEvidencia.tamanoMaximoBytes,
  });

  /// Lado mayor en píxeles tras redimensionar.
  final int ladoMaximo;

  /// Tamaño máximo del JPEG en bytes.
  final int tamanoMaximo;

  /// Procesa [original] de principio a fin en segundo plano (sin difuminado).
  Future<EvidenciaProcesada> procesar(Uint8List original, MarcaAgua marca) =>
      compute(_procesarEnIsolate, (original, marca, ladoMaximo, tamanoMaximo));

  /// Fase 1 en segundo plano: decodifica, endereza, redimensiona y entrega RGBA.
  ///
  /// Entre esta fase y [finalizar] se aplica el difuminado de rostros.
  Future<ImagenPreparada> preparar(Uint8List original) =>
      compute(_prepararEnIsolate, (original, ladoMaximo));

  /// Fase 2 en segundo plano: dHash, marca de agua y compresión ≤ 500 KB.
  Future<EvidenciaProcesada> finalizar(
    ImagenPreparada preparada,
    MarcaAgua marca,
  ) => compute(_finalizarEnIsolate, (preparada, marca, tamanoMaximo));

  static EvidenciaProcesada _procesarEnIsolate(
    (Uint8List, MarcaAgua, int, int) args,
  ) => procesarSincrono(
    args.$1,
    args.$2,
    ladoMaximo: args.$3,
    tamanoMaximo: args.$4,
  );

  static ImagenPreparada _prepararEnIsolate((Uint8List, int) args) =>
      prepararSincrono(args.$1, ladoMaximo: args.$2);

  static EvidenciaProcesada _finalizarEnIsolate(
    (ImagenPreparada, MarcaAgua, int) args,
  ) => finalizarSincrono(args.$1, args.$2, tamanoMaximo: args.$3);

  /// Pipeline completo síncrono (pruebas y uso dentro de un isolate).
  ///
  /// Lanza [FormatException] si [original] no es una imagen válida.
  static EvidenciaProcesada procesarSincrono(
    Uint8List original,
    MarcaAgua marca, {
    int ladoMaximo = 1600,
    int tamanoMaximo = FotoEvidencia.tamanoMaximoBytes,
  }) => finalizarSincrono(
    prepararSincrono(original, ladoMaximo: ladoMaximo),
    marca,
    tamanoMaximo: tamanoMaximo,
  );

  /// Decodifica, aplica la orientación EXIF y limita el lado mayor.
  ///
  /// Devuelve píxeles RGBA "derechos" (misma orientación que ve ML Kit al
  /// leer el archivo) y la escala aplicada, para mapear las cajas de rostros.
  static ImagenPreparada prepararSincrono(
    Uint8List original, {
    int ladoMaximo = 1600,
  }) {
    final decodificada = img.decodeImage(original);
    if (decodificada == null)
      throw const FormatException('La captura no es una imagen válida.');

    var imagen = img.bakeOrientation(decodificada);
    final anchoDerecho = imagen.width;
    if (max(imagen.width, imagen.height) > ladoMaximo) {
      final horizontal = imagen.width >= imagen.height;
      imagen = img.copyResize(
        imagen,
        width: horizontal ? ladoMaximo : null,
        height: horizontal ? null : ladoMaximo,
        interpolation: img.Interpolation.average,
      );
    }
    final rgba = imagen
        .convert(numChannels: 4)
        .getBytes(order: img.ChannelOrder.rgba);
    return ImagenPreparada(
      rgba: rgba,
      ancho: imagen.width,
      alto: imagen.height,
      escala: imagen.width / anchoDerecho,
    );
  }

  /// Convierte la imagen preparada (ya difuminada) en el JPEG final.
  static EvidenciaProcesada finalizarSincrono(
    ImagenPreparada preparada,
    MarcaAgua marca, {
    int tamanoMaximo = FotoEvidencia.tamanoMaximoBytes,
  }) {
    var imagen = preparada.aImagen();
    // Sin metadatos: ni GPS exacto, ni modelo, ni número de serie del teléfono.
    imagen.exif = img.ExifData();

    final phash = dHash(imagen);
    _estampar(imagen, marca);

    var calidad = 85;
    var bytes = img.encodeJpg(imagen, quality: calidad);
    while (bytes.length > tamanoMaximo) {
      if (calidad > 45) {
        calidad -= 10;
      } else {
        imagen = img.copyResize(
          imagen,
          width: (imagen.width * 0.8).round(),
          interpolation: img.Interpolation.average,
        );
        calidad = 70;
      }
      bytes = img.encodeJpg(imagen, quality: calidad);
    }

    return EvidenciaProcesada(
      bytes: bytes,
      sha256: sha256.convert(bytes).toString(),
      phashHex: phash,
      ancho: imagen.width,
      alto: imagen.height,
    );
  }

  /// Hash perceptual por diferencia (dHash) de 64 bits.
  ///
  /// Robusto a recompresión, cambios de tamaño y ligeros cambios de brillo,
  /// por lo que detecta la misma foto re-subida (HU-10). Se construye nibble
  /// a nibble para no depender de enteros de 64 bits (no existen en web).
  static String dHash(img.Image fuente) {
    final peq = img.copyResize(
      fuente,
      width: 9,
      height: 8,
      interpolation: img.Interpolation.average,
    );
    final hex = StringBuffer();
    var nibble = 0, bits = 0;
    for (var y = 0; y < 8; y++) {
      for (var x = 0; x < 8; x++) {
        final izq = peq.getPixel(x, y).luminance;
        final der = peq.getPixel(x + 1, y).luminance;
        nibble = (nibble << 1) | (izq > der ? 1 : 0);
        if (++bits == 4) {
          hex.write(nibble.toRadixString(16));
          nibble = 0;
          bits = 0;
        }
      }
    }
    return hex.toString();
  }

  /// Bits distintos entre dos dHash (0 = idénticos; ≤ 6 = casi idénticos).
  static int distanciaHamming(String a, String b) {
    var d = 0;
    for (var i = 0; i < a.length; i++) {
      var x = int.parse(a[i], radix: 16) ^ int.parse(b[i], radix: 16);
      while (x != 0) {
        d += x & 1;
        x >>= 1;
      }
    }
    return d;
  }

  static void _estampar(img.Image im, MarcaAgua marca) {
    final fuente = im.width >= 1000 ? img.arial24 : img.arial14;
    final lineas = marca.lineas;
    final alto = fuente.lineHeight * lineas.length + 24;
    final y0 = im.height - alto;

    img.fillRect(
      im,
      x1: 0,
      y1: y0,
      x2: im.width,
      y2: im.height,
      color: img.ColorRgba8(11, 13, 16, 200),
    );
    img.fillRect(
      im,
      x1: 0,
      y1: y0,
      x2: im.width,
      y2: y0 + 4,
      color: img.ColorRgb8(255, 179, 0),
    );

    var y = y0 + 12;
    for (var i = 0; i < lineas.length; i++) {
      img.drawString(
        im,
        lineas[i],
        font: fuente,
        x: 14,
        y: y,
        color: i == 0
            ? img.ColorRgb8(255, 179, 0)
            : img.ColorRgb8(237, 239, 242),
      );
      y += fuente.lineHeight;
    }
  }
}
