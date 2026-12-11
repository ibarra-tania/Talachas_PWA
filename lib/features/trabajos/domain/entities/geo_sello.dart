import 'package:equatable/equatable.dart';

/// Sello de ubicación y tiempo adquirido en el instante de la toma.
///
/// Es un objeto de valor inmutable: dos sellos con los mismos datos son iguales.
class GeoSello extends Equatable {
  /// Crea un sello.
  const GeoSello({
    required this.latitud,
    required this.longitud,
    required this.precisionM,
    required this.capturadoEn,
  });

  /// Latitud WGS84. **Privada**: nunca se publica.
  final double latitud;

  /// Longitud WGS84. **Privada**: nunca se publica.
  final double longitud;

  /// Radio de precisión del GPS en metros.
  final double precisionM;

  /// Hora del dispositivo (UTC) al capturar.
  final DateTime capturadoEn;

  /// Coordenadas redondeadas a ~1 km para la marca de agua visible.
  ///
  /// La foto puede publicarse; la coordenada exacta no (privacidad por diseño).
  String get aproximado =>
      '${latitud.toStringAsFixed(2)}, ${longitud.toStringAsFixed(2)}';

  @override
  List<Object?> get props => [latitud, longitud, precisionM, capturadoEn];
}
