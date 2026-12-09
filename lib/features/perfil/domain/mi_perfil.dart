import 'package:equatable/equatable.dart';

import '../../auth/domain/auth_repository.dart';

/// Perfil propio (tabla `perfiles`, solo legible por su dueño).
///
/// A diferencia de `PerfilPublico`, aquí la colonia se ve siempre: el dueño
/// decide en Privacidad si se publica o no.
class MiPerfil extends Equatable {
  /// Crea el perfil.
  const MiPerfil({
    required this.id,
    required this.slug,
    required this.nombre,
    this.rol = RolCuenta.trabajador,
    this.oficio,
    this.colonia,
    this.municipio,
    this.bio,
    this.fotoPath,
  });

  /// Lee una fila de `perfiles`.
  factory MiPerfil.fromJson(Map<String, dynamic> j) => MiPerfil(
        id: j['id'] as String,
        slug: j['slug'] as String,
        nombre: j['nombre_publico'] as String,
        // Copias viejas de la caché no traen `rol`: eran de maestros.
        rol: j.containsKey('rol') ? RolCuenta.desde(j['rol'] as String?) : RolCuenta.trabajador,
        oficio: j['oficio'] as String?,
        colonia: j['colonia'] as String?,
        municipio: j['municipio'] as String?,
        bio: j['bio'] as String?,
        fotoPath: j['foto_path'] as String?,
      );

  /// Columnas que se leen de `perfiles`.
  static const columnas = 'id, slug, nombre_publico, rol, oficio, colonia, municipio, bio, foto_path';

  /// Id (= auth.uid()).
  final String id;

  /// Identificador del enlace público `/m/<slug>`.
  final String slug;

  /// Nombre público.
  final String nombre;

  /// Maestro o cliente.
  final RolCuenta rol;

  /// Oficio principal (llave del catálogo).
  final String? oficio;

  /// Colonia.
  final String? colonia;

  /// Municipio.
  final String? municipio;

  /// Presentación corta.
  final String? bio;

  /// Ruta de la foto en el bucket público `avatares` (`<uid>/<archivo>`).
  final String? fotoPath;

  /// `true` si es maestro (tiene perfil público).
  bool get esMaestro => rol == RolCuenta.trabajador;

  /// Serializa (misma forma que la fila de la BD).
  Map<String, Object?> toJson() => {
        'id': id,
        'slug': slug,
        'nombre_publico': nombre,
        'rol': rol.valor,
        'oficio': oficio,
        'colonia': colonia,
        'municipio': municipio,
        'bio': bio,
        'foto_path': fotoPath,
      };

  /// Pasos que faltan para que el perfil inspire confianza.
  ///
  /// Para clientes solo importan nombre y colonia (los maestros ven a quién
  /// le cotizan); para maestros, además oficio y presentación.
  List<String> get pendientes => [
        if (_generico) 'Escribe tu nombre real o de negocio',
        if (esMaestro && oficio == null) 'Elige tu oficio',
        if ((colonia ?? '').trim().isEmpty) 'Agrega tu colonia',
        if (esMaestro && (bio ?? '').trim().isEmpty) 'Cuenta en una línea qué haces',
      ];

  /// Avance de 0 a 1 del perfil.
  double get completitud => 1 - pendientes.length / (esMaestro ? 4 : 2);

  /// El servidor crea el perfil como "Maestro XXXX"; se considera sin editar.
  bool get _generico => RegExp(r'^Maestro [0-9A-F]{4}$').hasMatch(nombre);

  @override
  List<Object?> get props => [id, slug, nombre, rol, oficio, colonia, municipio, bio, fotoPath];
}
