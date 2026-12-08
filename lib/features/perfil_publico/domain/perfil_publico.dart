import 'package:equatable/equatable.dart';

/// Perfil público de un maestro (proyección de `perfil_publico_view`).
///
/// Por construcción no tiene campos de teléfono, domicilio ni coordenadas:
/// no existen en la vista, así que no pueden filtrarse por error.
class PerfilPublico extends Equatable {
  /// Crea el perfil.
  const PerfilPublico({
    required this.slug,
    required this.nombre,
    required this.reputacion,
    required this.numResenas,
    required this.trabajosVerificados,
    required this.numAvales,
    required this.insigniaAvalado,
    required this.verificado,
    required this.miembroDesde,
    this.oficio,
    this.colonia,
    this.municipio,
    this.fotoUrl,
    this.bio,
    this.trabajos = const [],
    this.resenas = const [],
    this.aceptaWhatsapp = false,
  });

  /// El maestro autorizó el botón "Contactar por WhatsApp". El número NO
  /// está aquí: lo entrega la Edge Function solo al pulsar el botón.
  final bool aceptaWhatsapp;

  /// Etiqueta Hero compartida entre la tarjeta del directorio y el perfil.
  String get heroAvatar => 'avatar-$slug';

  /// Etiqueta Hero del nombre.
  String get heroNombre => 'nombre-$slug';

  /// Identificador del enlace `/m/<slug>`.
  final String slug;

  /// Nombre público.
  final String nombre;

  /// Oficio principal.
  final String? oficio;

  /// Colonia (null si el maestro no lo autorizó).
  final String? colonia;

  /// Municipio.
  final String? municipio;

  /// URL pública del avatar.
  final String? fotoUrl;

  /// Presentación.
  final String? bio;

  /// Promedio bayesiano 1–5.
  final double reputacion;

  /// Número de reseñas verificadas.
  final int numResenas;

  /// Texto de reputación para mostrar al público. Sin reseñas, el promedio
  /// bayesiano vale exactamente el valor previo (4.0): mostrarlo haría creer
  /// al cliente que alguien ya calificó al maestro, así que se dice "Nuevo".
  String get reputacionVisible => numResenas == 0 ? 'Nuevo' : reputacion.toStringAsFixed(1);

  /// Trabajos confirmados por clientes.
  final int trabajosVerificados;

  /// Avales recibidos de otros maestros.
  final int numAvales;

  /// Insignia "Maestro avalado" (≥ 3 avales).
  final bool insigniaAvalado;

  /// Tiene al menos un trabajo verificado.
  final bool verificado;

  /// Fecha de alta.
  final DateTime miembroDesde;

  /// Trabajos verificados con sus fotos públicas.
  final List<TrabajoPublico> trabajos;

  /// Reseñas verificadas.
  final List<ResenaPublica> resenas;

  /// Enlace compartible.
  Uri enlace(String baseUrl) => Uri.parse('$baseUrl/m/$slug');

  /// Serializa para la caché IndexedDB.
  Map<String, Object?> toJson() => {
        'slug': slug,
        'nombre': nombre,
        'oficio': oficio,
        'colonia': colonia,
        'municipio': municipio,
        'foto_url': fotoUrl,
        'bio': bio,
        'reputacion': reputacion,
        'num_resenas': numResenas,
        'trabajos_verificados': trabajosVerificados,
        'num_avales': numAvales,
        'insignia_avalado': insigniaAvalado,
        'verificado': verificado,
        'miembro_desde': miembroDesde.toIso8601String(),
        'trabajos': [for (final t in trabajos) t.toJson()],
        'resenas': [for (final r in resenas) r.toJson()],
        'acepta_whatsapp': aceptaWhatsapp,
      };

  /// Deserializa desde la caché.
  factory PerfilPublico.fromJson(Map<String, dynamic> j) => PerfilPublico(
        slug: j['slug'] as String,
        nombre: j['nombre'] as String,
        oficio: j['oficio'] as String?,
        colonia: j['colonia'] as String?,
        municipio: j['municipio'] as String?,
        fotoUrl: j['foto_url'] as String?,
        bio: j['bio'] as String?,
        reputacion: (j['reputacion'] as num).toDouble(),
        numResenas: j['num_resenas'] as int,
        trabajosVerificados: j['trabajos_verificados'] as int,
        numAvales: j['num_avales'] as int,
        insigniaAvalado: j['insignia_avalado'] as bool,
        verificado: j['verificado'] as bool,
        miembroDesde: DateTime.parse(j['miembro_desde'] as String),
        trabajos: [
          for (final t in (j['trabajos'] as List<dynamic>? ?? const []))
            TrabajoPublico.fromJson(t as Map<String, dynamic>),
        ],
        resenas: [
          for (final r in (j['resenas'] as List<dynamic>? ?? const []))
            ResenaPublica.fromJson(r as Map<String, dynamic>),
        ],
        aceptaWhatsapp: j['acepta_whatsapp'] as bool? ?? false,
      );

  @override
  List<Object?> get props =>
      [slug, nombre, reputacion, numResenas, trabajosVerificados, numAvales, trabajos, resenas, colonia, aceptaWhatsapp];
}

/// Trabajo verificado visible al público.
class TrabajoPublico extends Equatable {
  /// Crea el trabajo.
  const TrabajoPublico({required this.id, required this.titulo, required this.verificadoEn, this.descripcion, this.fotos = const []});

  /// Id.
  final String id;

  /// Título.
  final String titulo;

  /// Descripción.
  final String? descripcion;

  /// Hora de confirmación del cliente.
  final DateTime verificadoEn;

  /// URLs firmadas (temporales) de fotos autorizadas.
  final List<String> fotos;

  /// Serializa.
  Map<String, Object?> toJson() =>
      {'id': id, 'titulo': titulo, 'descripcion': descripcion, 'verificado_en': verificadoEn.toIso8601String(), 'fotos': fotos};

  /// Deserializa.
  factory TrabajoPublico.fromJson(Map<String, dynamic> j) => TrabajoPublico(
        id: j['id'] as String,
        titulo: j['titulo'] as String,
        descripcion: j['descripcion'] as String?,
        verificadoEn: DateTime.parse(j['verificado_en'] as String),
        fotos: (j['fotos'] as List<dynamic>? ?? const []).cast<String>(),
      );

  @override
  List<Object?> get props => [id, titulo, verificadoEn, fotos];
}

/// Reseña verificada (autor anónimo).
class ResenaPublica extends Equatable {
  /// Crea la reseña.
  const ResenaPublica({required this.id, required this.calificacion, required this.fecha, this.comentario});

  /// Id.
  final String id;

  /// 1–5.
  final int calificacion;

  /// Texto opcional.
  final String? comentario;

  /// Fecha.
  final DateTime fecha;

  /// Serializa.
  Map<String, Object?> toJson() =>
      {'id': id, 'calificacion': calificacion, 'comentario': comentario, 'created_at': fecha.toIso8601String()};

  /// Deserializa (misma forma que `resenas_publicas_view`).
  factory ResenaPublica.fromJson(Map<String, dynamic> j) => ResenaPublica(
        id: j['id'] as String,
        calificacion: j['calificacion'] as int,
        comentario: j['comentario'] as String?,
        fecha: DateTime.parse(j['created_at'] as String),
      );

  @override
  List<Object?> get props => [id, calificacion, comentario, fecha];
}

/// Resultado del repositorio con semántica Stale-While-Revalidate.
sealed class EstadoPerfil {
  const EstadoPerfil();
}

/// Perfil disponible. [obsoleto] = viene de caché y la red no respondió aún / falló.
final class PerfilDisponible extends EstadoPerfil {
  /// Crea el estado.
  const PerfilDisponible(this.perfil, {required this.obsoleto});

  /// Perfil.
  final PerfilPublico perfil;

  /// `true` si es la copia local.
  final bool obsoleto;
}

/// El slug no existe o el maestro retiró su perfil.
final class PerfilNoEncontrado extends EstadoPerfil {
  /// Crea el estado.
  const PerfilNoEncontrado();
}

/// Sin red y sin caché.
final class PerfilSinDatos extends EstadoPerfil {
  /// Crea el estado.
  const PerfilSinDatos();
}

/// Contrato del repositorio de perfiles públicos.
abstract interface class PerfilRepository {
  /// Emite la copia en caché (si existe) y luego la versión fresca.
  Stream<EstadoPerfil> observar(String slug);

  /// Notifica cuando un trabajo del maestro se verifica (Realtime Broadcast).
  Stream<void> verificacionesEnVivo(String slug);

  /// Busca maestros por oficio y colonia (HU-09).
  Future<List<PerfilPublico>> buscar({String? oficio, String? colonia, int pagina = 0});
}
