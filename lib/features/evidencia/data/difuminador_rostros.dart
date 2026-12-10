import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image/image.dart' as img;

import '../domain/protector_rostros.dart';
import 'procesador_evidencia.dart';

/// Aplica desenfoque irreversible sobre las zonas de rostros.
abstract interface class Difuminador {
  /// Devuelve nuevos píxeles RGBA con las [zonas] difuminadas.
  Future<Uint8List> difuminar(ImagenPreparada imagen, List<ui.Rect> zonas);
}

/// Difuminado con el motor gráfico de Flutter (`ImageFilter.blur`, GPU).
///
/// Por cada zona se recorta el lienzo a la caja y se vuelve a pintar la
/// imagen completa con un `ImageFilter.blur`: el desenfoque muestrea los
/// píxeles vecinos reales (no transparencia), así no queda un borde nítido.
/// Debe ejecutarse en el isolate principal (usa `dart:ui`).
class DifuminadorImageFilter implements Difuminador {
  /// Crea el difuminador.
  const DifuminadorImageFilter();

  @override
  Future<Uint8List> difuminar(
    ImagenPreparada imagen,
    List<ui.Rect> zonas,
  ) async {
    if (zonas.isEmpty) return imagen.rgba;

    final listo = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      imagen.rgba,
      imagen.ancho,
      imagen.alto,
      ui.PixelFormat.rgba8888,
      listo.complete,
    );
    final fuente = await listo.future;

    final grabadora = ui.PictureRecorder();
    final lienzo = ui.Canvas(grabadora)
      ..drawImage(fuente, ui.Offset.zero, ui.Paint());
    for (final zona in zonas) {
      final sigma = ZonasPrivadas.sigmaPara(zona);
      lienzo
        ..save()
        ..clipRect(zona)
        ..drawImage(
          fuente,
          ui.Offset.zero,
          ui.Paint()
            ..imageFilter = ui.ImageFilter.blur(
              sigmaX: sigma,
              sigmaY: sigma,
              tileMode: ui.TileMode.clamp,
            ),
        )
        ..restore();
    }

    final resultado = await grabadora.endRecording().toImage(
      imagen.ancho,
      imagen.alto,
    );
    final datos = await resultado.toByteData(
      format: ui.ImageByteFormat.rawRgba,
    );
    fuente.dispose();
    resultado.dispose();
    if (datos == null)
      throw StateError('No se pudo leer la imagen difuminada.');
    return datos.buffer.asUint8List(datos.offsetInBytes, datos.lengthInBytes);
  }
}

/// Difuminado en Dart puro (`package:image`): respaldo si la GPU falla y
/// referencia determinista para las pruebas unitarias.
class DifuminadorDartPuro implements Difuminador {
  /// Crea el difuminador.
  const DifuminadorDartPuro();

  @override
  Future<Uint8List> difuminar(
    ImagenPreparada imagen,
    List<ui.Rect> zonas,
  ) async => difuminarSincrono(imagen, zonas);

  /// Versión síncrona.
  static Uint8List difuminarSincrono(
    ImagenPreparada imagen,
    List<ui.Rect> zonas,
  ) {
    final destino = img.Image.from(imagen.aImagen());
    for (final z in zonas) {
      final x = z.left.floor(), y = z.top.floor();
      final w = z.width.ceil(), h = z.height.ceil();
      // Pixelado + desenfoque: doblemente irreversible.
      final recorte = img.copyCrop(destino, x: x, y: y, width: w, height: h);
      final bloques = img.copyResize(
        recorte,
        width: (w / 12).ceil().clamp(1, w),
        interpolation: img.Interpolation.average,
      );
      final borroso = img.gaussianBlur(
        img.copyResize(
          bloques,
          width: w,
          height: h,
          interpolation: img.Interpolation.linear,
        ),
        radius: (ZonasPrivadas.sigmaPara(z) / 2).round(),
      );
      img.compositeImage(destino, borroso, dstX: x, dstY: y);
    }
    return destino.getBytes(order: img.ChannelOrder.rgba);
  }
}

/// Usa la GPU y, si falla, el respaldo en Dart: nunca deja pasar la foto
/// sin difuminar por un error del motor gráfico.
class DifuminadorConRespaldo implements Difuminador {
  /// Crea el difuminador.
  const DifuminadorConRespaldo({
    this.principal = const DifuminadorImageFilter(),
    this.respaldo = const DifuminadorDartPuro(),
  });

  /// Implementación preferida.
  final Difuminador principal;

  /// Implementación de respaldo.
  final Difuminador respaldo;

  @override
  Future<Uint8List> difuminar(
    ImagenPreparada imagen,
    List<ui.Rect> zonas,
  ) async {
    try {
      return await principal.difuminar(imagen, zonas);
    } on Object {
      return respaldo.difuminar(imagen, zonas);
    }
  }
}
