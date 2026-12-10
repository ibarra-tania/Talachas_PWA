import 'dart:async';

import 'package:geolocator/geolocator.dart';

import '../../../core/error/failures.dart';
import '../../../core/error/result.dart';
import '../../trabajos/domain/entities/geo_sello.dart';

/// Adquisición de ubicación para sellar evidencia, con controles antifraude.
///
/// Rechaza: servicio apagado, permisos negados, ubicación simulada
/// (`isMocked`, apps de "fake GPS"), lecturas viejas en caché y precisión
/// peor que el umbral.
class ServicioUbicacion {
  /// Crea el servicio. [plataforma] es inyectable para pruebas.
  ServicioUbicacion({
    GeolocatorPlatform? plataforma,
    DateTime Function()? reloj,
  }) : _geo = plataforma ?? GeolocatorPlatform.instance,
       _reloj = reloj ?? DateTime.now;

  final GeolocatorPlatform _geo;
  final DateTime Function() _reloj;

  /// Antigüedad máxima aceptada de una lectura.
  static const antiguedadMaxima = Duration(minutes: 2);

  /// Verifica y, si hace falta, solicita el permiso de ubicación.
  Future<Result<void>> asegurarPermiso() async {
    if (!await _geo.isLocationServiceEnabled()) {
      return const Err(
        PermissionFailure(
          'Activa la ubicación del teléfono para sellar tus fotos.',
        ),
      );
    }
    var permiso = await _geo.checkPermission();
    if (permiso == LocationPermission.denied)
      permiso = await _geo.requestPermission();
    return switch (permiso) {
      LocationPermission.deniedForever => const Err(
        PermissionFailure(
          'La ubicación está bloqueada. Habilítala en Ajustes para registrar evidencia.',
          permanente: true,
        ),
      ),
      LocationPermission.denied => const Err(
        PermissionFailure('Sin ubicación no podemos sellar la evidencia.'),
      ),
      _ => const Ok(null),
    };
  }

  /// Obtiene un [GeoSello] fresco con precisión ≤ [precisionMaximaM].
  Future<Result<GeoSello>> obtenerSello({required int precisionMaximaM}) async {
    final permiso = await asegurarPermiso();
    if (permiso case Err(:final failure)) return Err(failure);

    try {
      final pos = await _geo.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.best,
          timeLimit: Duration(seconds: 15),
        ),
      );
      if (pos.isMocked) {
        return const Err(
          ValidationFailure(
            'Detectamos una ubicación simulada.',
            codigo: 'GPS_SIMULADO',
          ),
        );
      }
      if (_reloj().difference(pos.timestamp).abs() > antiguedadMaxima) {
        return const Err(
          ValidationFailure(
            'La ubicación está desactualizada. Intenta de nuevo.',
            codigo: 'GPS_VIEJO',
          ),
        );
      }
      if (pos.accuracy > precisionMaximaM) {
        return Err(
          ValidationFailure(
            'Señal GPS débil (±${pos.accuracy.round()} m). Sal a cielo abierto un momento.',
            codigo: 'GPS_IMPRECISO',
          ),
        );
      }
      return Ok(
        GeoSello(
          latitud: pos.latitude,
          longitud: pos.longitude,
          precisionM: pos.accuracy,
          capturadoEn: _reloj().toUtc(),
        ),
      );
    } on TimeoutException {
      return const Err(
        ValidationFailure('No hubo señal GPS en 15 s.', codigo: 'GPS_TIMEOUT'),
      );
    } on LocationServiceDisabledException {
      return const Err(PermissionFailure('Activa la ubicación del teléfono.'));
    }
  }

  /// Precisión en vivo (metros) para el indicador del visor.
  Stream<double> precisionEnVivo() => _geo
      .getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.best,
        ),
      )
      .map((p) => p.accuracy);

  /// Abre los ajustes de la app (permiso bloqueado).
  Future<bool> abrirAjustes() => _geo.openAppSettings();
}
