import 'package:freezed_annotation/freezed_annotation.dart';

import '../../domain/entities/foto_evidencia.dart';
import '../../domain/entities/geo_sello.dart';
import '../../domain/entities/trabajo.dart';

part 'trabajo_dto.freezed.dart';
part 'trabajo_dto.g.dart';

/// DTO de la tabla `public.trabajos` (contrato: docs/openapi.yaml#/components/schemas/TrabajoInsert).
///
/// `toJson` solo serializa columnas con GRANT de INSERT; las de solo lectura
/// (`estado`, `registrado_en`) se excluyen con `includeToJson: false`.
@freezed
abstract class TrabajoDto with _$TrabajoDto {
  /// Crea el DTO.
  const factory TrabajoDto({
    required String id,
    required String trabajadorId,
    required String titulo,
    String? descripcion,
    required String oficio,
    String? colonia,
    String? municipio,
    required double latitud,
    required double longitud,
    required double precisionM,
    required DateTime capturadoEn,
    @JsonKey(includeToJson: false) String? estado,
    @JsonKey(includeToJson: false) DateTime? registradoEn,
  }) = _TrabajoDto;

  const TrabajoDto._();

  /// Deserializa una fila de PostgREST.
  factory TrabajoDto.fromJson(Map<String, dynamic> json) =>
      _$TrabajoDtoFromJson(json);

  /// Construye el DTO desde la entidad de dominio.
  factory TrabajoDto.fromEntity(Trabajo t, {required String trabajadorId}) =>
      TrabajoDto(
        id: t.id,
        trabajadorId: trabajadorId,
        titulo: t.titulo.trim(),
        descripcion: t.descripcion?.trim(),
        oficio: t.oficio,
        colonia: t.colonia,
        municipio: t.municipio,
        latitud: t.sello.latitud,
        longitud: t.sello.longitud,
        precisionM: t.sello.precisionM,
        capturadoEn: t.sello.capturadoEn.toUtc(),
      );

  /// Estado de verificación tipado.
  EstadoTrabajo get estadoDominio => EstadoTrabajo.desdeDb(estado ?? '');
}

/// DTO de la tabla `public.fotos_trabajo`.
@freezed
abstract class FotoDto with _$FotoDto {
  /// Crea el DTO.
  const factory FotoDto({
    required String id,
    required String trabajoId,
    required String trabajadorId,
    required String etapa,
    required String storagePath,
    required String sha256,
    required String phashHex,
    required int tamanoBytes,
    required double latitud,
    required double longitud,
    required double precisionM,
    required DateTime capturadaEn,
  }) = _FotoDto;

  /// Deserializa una fila de PostgREST.
  factory FotoDto.fromJson(Map<String, dynamic> json) =>
      _$FotoDtoFromJson(json);

  /// Construye el DTO desde la entidad de dominio.
  factory FotoDto.fromEntity(FotoEvidencia f, {required String trabajadorId}) =>
      FotoDto(
        id: f.id,
        trabajoId: f.trabajoId,
        trabajadorId: trabajadorId,
        etapa: f.etapa.name,
        storagePath: f.rutaRemota(trabajadorId),
        sha256: f.sha256,
        phashHex: f.phashHex,
        tamanoBytes: f.tamanoBytes,
        latitud: f.sello.latitud,
        longitud: f.sello.longitud,
        precisionM: f.sello.precisionM,
        capturadaEn: f.sello.capturadoEn.toUtc(),
      );
}

/// Conversión del sello para reutilizar en mapeos locales.
extension GeoSelloJson on GeoSello {
  /// Mapa con nombres de columna de base de datos.
  Map<String, Object?> toColumnas({String sufijo = 'capturado_en'}) => {
    'latitud': latitud,
    'longitud': longitud,
    'precision_m': precisionM,
    sufijo: capturadoEn.toUtc().toIso8601String(),
  };
}
