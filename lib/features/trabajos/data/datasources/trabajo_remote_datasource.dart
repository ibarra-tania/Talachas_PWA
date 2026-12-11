import 'dart:async';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/trabajo_dto.dart';

/// Acceso remoto a trabajos y evidencia en Supabase.
///
/// Todas las escrituras son **idempotentes** para que la cola pueda
/// reintentar sin miedo:
/// * Storage: `upsert: true` sobre una ruta determinista.
/// * PostgREST: `upsert(..., ignoreDuplicates: true)` → `ON CONFLICT DO NOTHING`.
class TrabajoRemoteDataSource {
  /// Crea el datasource.
  const TrabajoRemoteDataSource(this._client);

  final SupabaseClient _client;

  /// Bucket privado de evidencias.
  static const bucket = 'evidencias';

  /// Id del usuario autenticado o `null`.
  String? get uidActual => _client.auth.currentUser?.id;

  /// Tope por foto (~150 KB): sobra con 3G lento y evita esperar a una
  /// conexión muerta (p. ej. el teléfono pasó de datos a Wi-Fi a media subida).
  /// Al vencer lanza [TimeoutException] → `NetworkFailure` → reintento en segundos.
  static const limiteFoto = Duration(seconds: 30);

  /// Tope para las escrituras en PostgREST.
  static const limiteEscritura = Duration(seconds: 15);

  /// Sube (o reemplaza) el JPEG en `evidencias/<ruta>`.
  Future<void> subirFoto({required String ruta, required Uint8List bytes}) async {
    await _client.storage
        .from(bucket)
        .uploadBinary(
          ruta,
          bytes,
          fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: true, cacheControl: '31536000'),
        )
        .timeout(limiteFoto);
  }

  /// Inserta el trabajo si no existe.
  Future<void> upsertTrabajo(TrabajoDto dto) async {
    await _client
        .from('trabajos')
        .upsert(dto.toJson(), onConflict: 'id', ignoreDuplicates: true)
        .timeout(limiteEscritura);
  }

  /// Inserta las filas de fotos que no existan.
  Future<void> upsertFotos(List<FotoDto> dtos) async {
    if (dtos.isEmpty) return;
    await _client
        .from('fotos_trabajo')
        .upsert(dtos.map((d) => d.toJson()).toList(), onConflict: 'id', ignoreDuplicates: true)
        .timeout(limiteEscritura);
  }

  /// URL firmadas temporales de fotos propias (política `evidencias_dueno_lee`).
  ///
  /// Las rutas que no existan o no se puedan firmar se omiten del resultado.
  Future<Map<String, String>> firmarFotos(List<String> rutas, {int segundos = 3600}) async {
    final firmadas = await Future.wait(
      rutas.map((ruta) async {
        try {
          return MapEntry(ruta, await _client.storage.from(bucket).createSignedUrl(ruta, segundos));
        } on Object {
          return null;
        }
      }),
    );
    return Map.fromEntries(firmadas.nonNulls);
  }

  /// Estados de verificación de los trabajos indicados (para refrescar la UI).
  Future<Map<String, String>> estados(List<String> ids) async {
    if (ids.isEmpty) return const {};
    final filas = await _client.from('trabajos').select('id, estado').inFilter('id', ids);
    return {for (final f in filas) f['id'] as String: f['estado'] as String};
  }
}
