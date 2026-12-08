import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Escribe [bytes] en el directorio privado de evidencias y devuelve la ruta.
///
/// El directorio de documentos de la app no es visible para la galería ni para
/// otras apps (sandbox de Android/iOS).
Future<String> guardarEvidencia(String nombre, Uint8List bytes) async {
  final base = await getApplicationDocumentsDirectory();
  final dir = Directory(p.join(base.path, 'evidencias'));
  if (!dir.existsSync()) await dir.create(recursive: true);
  final archivo = File(p.join(dir.path, nombre));
  await archivo.writeAsBytes(bytes, flush: true);
  return archivo.path;
}

/// Lee un archivo local.
Future<Uint8List> leerArchivo(String ruta) => File(ruta).readAsBytes();

/// Borra un archivo si existe (tras sincronizar, libera espacio).
Future<void> borrarArchivo(String ruta) async {
  final f = File(ruta);
  if (f.existsSync()) await f.delete();
}

/// `true` si el archivo sigue en el teléfono (tras sincronizar se borra).
bool existeArchivo(String ruta) => File(ruta).existsSync();
