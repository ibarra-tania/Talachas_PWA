import 'package:equatable/equatable.dart';

/// Perfil propio del trabajador (tabla `perfiles`, solo legible por su dueño).
///
/// A diferencia de `PerfilPublico`, aquí la colonia se ve siempre: el dueño
/// decide en Privacidad si se publica o no.
class MiPerfil extends Equatable {
  /// Crea el perfil.
  const MiPerfil({
    required this.id,
    required this.slug,
    required this.nombre,
    this.oficio,
    this.colonia,
    this.municipio,
    this.bio,
  });

  /// Lee una fila de `perfiles`.
  factory MiPerfil.fromJson(Map<String, dynamic> j) => MiPerfil(
        id: j['id'] as String,
        slug: j['slug'] as String,
        nombre: j['nombre_publico'] as String,
        oficio: j['oficio'] as String?,
        colonia: j['colonia'] as String?,
        municipio: j['municipio'] as String?,
        bio: j['bio'] as String?,
      );

  /// Id (= auth.uid()).
  final String id;

  /// Identificador del enlace público `/m/<slug>`.
  final String slug;

  /// Nombre público.
  final String nombre;

  /// Oficio principal (llave del catálogo).
  final String? oficio;

  /// Colonia.
  final String? colonia;

  /// Municipio.
  final String? municipio;

  /// Presentación corta.
  final String? bio;

  /// Serializa (misma forma que la fila de la BD).
  Map<String, Object?> toJson() => {
        'id': id,
        'slug': slug,
        'nombre_publico': nombre,
        'oficio': oficio,
        'colonia': colonia,
        'municipio': municipio,
        'bio': bio,
      };

  /// Pasos que faltan para que el perfil público inspire confianza.
  List<String> get pendientes => [
        if (_generico) 'Escribe tu nombre real o de negocio',
        if (oficio == null) 'Elige tu oficio',
        if ((colonia ?? '').trim().isEmpty) 'Agrega tu colonia',
        if ((bio ?? '').trim().isEmpty) 'Cuenta en una línea qué haces',
      ];

  /// Avance de 0 a 1 del perfil.
  double get completitud => 1 - pendientes.length / 4;

  /// El servidor crea el perfil como "Maestro XXXX"; se considera sin editar.
  bool get _generico => RegExp(r'^Maestro [0-9A-F]{4}$').hasMatch(nombre);

  @override
  List<Object?> get props => [id, slug, nombre, oficio, colonia, municipio, bio];
}
