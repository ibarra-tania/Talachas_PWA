import 'package:equatable/equatable.dart';

import 'geo_sello.dart';

/// Momento de la obra que documenta una foto.
enum EtapaFoto {
  /// Antes de empezar.
  antes,

  /// Durante el trabajo.
  durante,

  /// Trabajo terminado.
  despues;

  /// Etiqueta para la interfaz.
  String get etiqueta => switch (this) {
        EtapaFoto.antes => 'Antes',
        EtapaFoto.durante => 'Durante',
        EtapaFoto.despues => 'Después',
      };
}

/// Fotografía sellada tomada con la cámara de la app.
class FotoEvidencia extends Equatable {
  /// Crea una foto de evidencia.
  const FotoEvidencia({
    required this.id,
    required this.trabajoId,
    required this.etapa,
    required this.rutaLocal,
    required this.sha256,
    required this.phashHex,
    required this.tamanoBytes,
    required this.sello,
    this.subida = false,
  });

  /// Tamaño máximo permitido tras la compresión (HU-03).
  static const int tamanoMaximoBytes = 512000;

  /// UUID v4 generado en el dispositivo (idempotencia).
  final String id;

  /// Trabajo al que pertenece.
  final String trabajoId;

  /// Etapa documentada.
  final EtapaFoto etapa;

  /// Ruta del JPEG ya comprimido en el almacenamiento privado de la app.
  final String rutaLocal;

  /// SHA-256 del archivo final.
  final String sha256;

  /// dHash perceptual de 64 bits (16 caracteres hex).
  final String phashHex;

  /// Tamaño en bytes (≤ [tamanoMaximoBytes]).
  final int tamanoBytes;

  /// Ubicación y hora de la toma.
  final GeoSello sello;

  /// `true` cuando el archivo ya está en Supabase Storage.
  final bool subida;

  /// Ruta en el bucket privado `evidencias`.
  String rutaRemota(String trabajadorId) => '$trabajadorId/$trabajoId/$id.jpg';

  /// Copia con cambios.
  FotoEvidencia copyWith({bool? subida}) => FotoEvidencia(
        id: id,
        trabajoId: trabajoId,
        etapa: etapa,
        rutaLocal: rutaLocal,
        sha256: sha256,
        phashHex: phashHex,
        tamanoBytes: tamanoBytes,
        sello: sello,
        subida: subida ?? this.subida,
      );

  @override
  List<Object?> get props => [id, trabajoId, etapa, rutaLocal, sha256, phashHex, tamanoBytes, sello, subida];
}
