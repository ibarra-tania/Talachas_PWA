/// Imagen desde un archivo del teléfono. En web no hay archivos locales.
library;

export 'imagen_local_stub.dart' if (dart.library.io) 'imagen_local_io.dart';
