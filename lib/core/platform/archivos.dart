/// Operaciones de archivo locales (solo móvil). En web son no-op, porque la
/// PWA no captura evidencia.
library;

export 'archivos_stub.dart' if (dart.library.io) 'archivos_io.dart';
