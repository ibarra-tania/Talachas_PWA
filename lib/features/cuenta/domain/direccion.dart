import 'package:equatable/equatable.dart';

/// Cómo se obtuvo la dirección. La fase 2 (ubicación híbrida) agrega GPS.
enum FuenteDireccion {
  /// Escrita a mano.
  manual('manual'),

  /// Tomada del GPS y geocodificada.
  gps('gps'),

  /// Tomada del GPS y corregida a mano.
  gpsEditada('gps_editada');

  const FuenteDireccion(this.valor);

  /// Valor en la BD.
  final String valor;

  /// Lee el valor de la BD.
  static FuenteDireccion desde(String? v) => values.firstWhere((f) => f.valor == v, orElse: () => manual);
}

/// Domicilio guardado (tabla `direcciones`, privada).
///
/// Es la forma persistida del `LocationModel` de la fase 2: los campos de
/// texto los llena la persona o la geocodificación inversa; las coordenadas,
/// el GPS (opcionales; van juntas o no van).
class Direccion extends Equatable {
  /// Crea una dirección.
  const Direccion({
    this.id,
    required this.etiqueta,
    required this.calle,
    required this.numeroExterior,
    required this.colonia,
    required this.codigoPostal,
    required this.municipio,
    this.numeroInterior,
    this.estado,
    this.referencias,
    this.latitud,
    this.longitud,
    this.precisionM,
    this.fuente = FuenteDireccion.manual,
    this.predeterminada = false,
  });

  /// Lee una fila de `direcciones`.
  factory Direccion.fromJson(Map<String, dynamic> j) => Direccion(
        id: j['id'] as String?,
        etiqueta: j['etiqueta'] as String,
        calle: j['calle'] as String,
        numeroExterior: j['numero_exterior'] as String,
        numeroInterior: j['numero_interior'] as String?,
        colonia: j['colonia'] as String,
        codigoPostal: j['codigo_postal'] as String,
        municipio: j['municipio'] as String,
        estado: j['estado'] as String?,
        referencias: j['referencias'] as String?,
        latitud: (j['latitud'] as num?)?.toDouble(),
        longitud: (j['longitud'] as num?)?.toDouble(),
        precisionM: (j['precision_m'] as num?)?.toDouble(),
        fuente: FuenteDireccion.desde(j['fuente'] as String?),
        predeterminada: j['predeterminada'] as bool? ?? false,
      );

  /// Columnas que se leen.
  static const columnas = 'id, etiqueta, calle, numero_exterior, numero_interior, colonia, codigo_postal, '
      'municipio, estado, referencias, latitud, longitud, precision_m, fuente, predeterminada';

  /// Id (null mientras no se guarda).
  final String? id;

  /// Nombre corto: "Casa", "Taller", "Obra Narvarte".
  final String etiqueta;

  /// Calle.
  final String calle;

  /// Número exterior (puede ser "S/N" o "Mz 4 Lt 12").
  final String numeroExterior;

  /// Número interior.
  final String? numeroInterior;

  /// Colonia o barrio.
  final String colonia;

  /// Código postal de 5 dígitos.
  final String codigoPostal;

  /// Municipio o alcaldía.
  final String municipio;

  /// Estado.
  final String? estado;

  /// Referencias visuales ("portón verde, junto a la tienda").
  final String? referencias;

  /// Latitud (GPS).
  final double? latitud;

  /// Longitud (GPS).
  final double? longitud;

  /// Precisión del GPS en metros.
  final double? precisionM;

  /// Origen de los datos.
  final FuenteDireccion fuente;

  /// La que se propone primero al pedir una cotización.
  final bool predeterminada;

  /// "Av. Universidad 1200, int. 4".
  String get lineaCalle => [
        '$calle $numeroExterior',
        if ((numeroInterior ?? '').trim().isNotEmpty) 'int. ${numeroInterior!.trim()}',
      ].join(', ');

  /// "Xoco, 03330 Benito Juárez, CDMX".
  String get lineaZona => [
        colonia,
        '$codigoPostal $municipio',
        if ((estado ?? '').trim().isNotEmpty) estado!.trim(),
      ].join(', ');

  /// Columnas que se escriben (sin `id`, `usuario_id` ni `predeterminada`).
  Map<String, Object?> toJson() {
    String? limpio(String? s) => (s == null || s.trim().isEmpty) ? null : s.trim();
    return {
      'etiqueta': etiqueta.trim(),
      'calle': calle.trim(),
      'numero_exterior': numeroExterior.trim(),
      'numero_interior': limpio(numeroInterior),
      'colonia': colonia.trim(),
      'codigo_postal': codigoPostal.trim(),
      'municipio': municipio.trim(),
      'estado': limpio(estado),
      'referencias': limpio(referencias),
      'latitud': latitud,
      'longitud': longitud,
      'precision_m': precisionM,
      'fuente': fuente.valor,
    };
  }

  @override
  List<Object?> get props => [
        id, etiqueta, calle, numeroExterior, numeroInterior, colonia, codigoPostal, municipio, //
        estado, referencias, latitud, longitud, precisionM, fuente, predeterminada,
      ];
}
