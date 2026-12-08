import 'package:equatable/equatable.dart';

import 'foto_evidencia.dart';
import 'geo_sello.dart';

/// Estado de verificación en el servidor.
enum EstadoTrabajo {
  /// Registrado, esperando confirmación del cliente.
  pendienteConfirmacion,

  /// Confirmado por el cliente mediante QR u OTP.
  verificado,

  /// Retenido por revisión antifraude.
  enRevision;

  /// Convierte el valor del enum de PostgreSQL.
  static EstadoTrabajo desdeDb(String v) => switch (v) {
        'verificado' => EstadoTrabajo.verificado,
        'en_revision' => EstadoTrabajo.enRevision,
        _ => EstadoTrabajo.pendienteConfirmacion,
      };
}

/// Estado del trabajo respecto a la nube (solo existe en el dispositivo).
enum EstadoSync {
  /// Guardado localmente, en cola.
  pendiente,

  /// Enviándose ahora.
  enviando,

  /// Ya existe en Supabase.
  sincronizado,

  /// Superó el máximo de reintentos; requiere atención.
  fallido,
}

/// Trabajo realizado por un maestro, respaldado con evidencia.
class Trabajo extends Equatable {
  /// Crea un trabajo.
  const Trabajo({
    required this.id,
    required this.titulo,
    required this.oficio,
    required this.sello,
    required this.fotos,
    this.descripcion,
    this.colonia,
    this.municipio,
    this.estado = EstadoTrabajo.pendienteConfirmacion,
    this.estadoSync = EstadoSync.pendiente,
  });

  /// UUID v4 generado en el dispositivo: llave de idempotencia.
  final String id;

  /// Título corto ("Cambio de tinaco de 1100 L").
  final String titulo;

  /// Descripción opcional.
  final String? descripcion;

  /// Oficio aplicado (catálogo de `perfiles.oficio`).
  final String oficio;

  /// Colonia (pública solo con consentimiento).
  final String? colonia;

  /// Municipio.
  final String? municipio;

  /// Ubicación/hora del registro (la de la primera foto).
  final GeoSello sello;

  /// Evidencia fotográfica (1 a 9).
  final List<FotoEvidencia> fotos;

  /// Estado de verificación.
  final EstadoTrabajo estado;

  /// Estado frente a la nube.
  final EstadoSync estadoSync;

  /// Copia con cambios.
  Trabajo copyWith({EstadoTrabajo? estado, EstadoSync? estadoSync, List<FotoEvidencia>? fotos}) => Trabajo(
        id: id,
        titulo: titulo,
        descripcion: descripcion,
        oficio: oficio,
        colonia: colonia,
        municipio: municipio,
        sello: sello,
        fotos: fotos ?? this.fotos,
        estado: estado ?? this.estado,
        estadoSync: estadoSync ?? this.estadoSync,
      );

  @override
  List<Object?> get props =>
      [id, titulo, descripcion, oficio, colonia, municipio, sello, fotos, estado, estadoSync];
}
