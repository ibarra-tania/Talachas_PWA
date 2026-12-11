import 'dart:typed_data';

/// No disponible en web.
Future<String> guardarEvidencia(String nombre, Uint8List bytes) =>
    throw UnsupportedError(
      'La captura de evidencia solo existe en la app nativa.',
    );

/// No disponible en web.
Future<Uint8List> leerArchivo(String ruta) =>
    throw UnsupportedError('Sin sistema de archivos en web.');

/// No-op en web.
Future<void> borrarArchivo(String ruta) async {}

/// En web nunca hay archivos locales de evidencia.
bool existeArchivo(String ruta) => false;
