/// De dónde se puede mostrar una foto de evidencia.
///
/// Tras sincronizar, la cola borra el JPEG del teléfono para liberar espacio,
/// así que una foto vive en uno de dos lugares:
/// * **Local**: aún no se sube (o no se ha borrado).
/// * **Remota**: ya está en el bucket privado `evidencias`; se muestra con una
///   URL firmada temporal que solo el dueño puede pedir (política RLS).
sealed class FuenteFoto {
  const FuenteFoto();
}

/// JPEG en el almacenamiento privado de la app.
final class FotoLocal extends FuenteFoto {
  /// Crea la fuente.
  const FotoLocal(this.ruta);

  /// Ruta absoluta del archivo.
  final String ruta;
}

/// JPEG en Supabase Storage, accesible por URL firmada.
final class FotoRemota extends FuenteFoto {
  /// Crea la fuente.
  const FotoRemota(this.url);

  /// URL firmada (vence en una hora).
  final String url;
}

/// No está en el teléfono y no se pudo firmar (sin señal o sin sesión).
final class FotoNoDisponible extends FuenteFoto {
  /// Crea la fuente.
  const FotoNoDisponible();
}
