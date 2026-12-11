import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/perfil_publico.dart';
import 'perfil_cache_datasource.dart';

/// Fuente remota: solo consulta **vistas públicas** (nunca tablas).
class PerfilRemoteDataSource {
  /// Crea la fuente.
  const PerfilRemoteDataSource(this._client);

  final SupabaseClient _client;

  /// Vigencia de las URL firmadas de fotos.
  static const vigenciaFirmaSeg = 3600;

  /// Descarga el perfil completo o `null` si no existe.
  Future<PerfilPublico?> obtener(String slug) async {
    final fila = await _client
        .from('perfil_publico_view')
        .select()
        .eq('slug', slug)
        .maybeSingle();
    if (fila == null) return null;

    final (trabajos, resenas) = await (
      _client
          .from('trabajos_publicos_view')
          .select('id, titulo, descripcion, verificado_en')
          .eq('slug', slug)
          .order('verificado_en', ascending: false)
          .limit(30),
      _client
          .from('resenas_publicas_view')
          .select('id, calificacion, comentario, created_at')
          .eq('slug', slug)
          .order('created_at', ascending: false)
          .limit(20),
    ).wait;

    final fotosPorTrabajo = await _fotosFirmadas([
      for (final t in trabajos) t['id'] as String,
    ]);

    return _desdeVista(
      fila,
      trabajos: [
        for (final t in trabajos)
          TrabajoPublico(
            id: t['id'] as String,
            titulo: t['titulo'] as String,
            descripcion: t['descripcion'] as String?,
            verificadoEn: DateTime.parse(t['verificado_en'] as String),
            fotos: fotosPorTrabajo[t['id']] ?? const [],
          ),
      ],
      resenas: [for (final r in resenas) ResenaPublica.fromJson(r)],
    );
  }

  /// URL firmadas temporales; la política de Storage solo firma lo que la
  /// vista `fotos_publicas_view` autoriza (consentimiento + revisión).
  Future<Map<String, List<String>>> _fotosFirmadas(
    List<String> trabajoIds,
  ) async {
    if (trabajoIds.isEmpty) return const {};
    final fotos = await _client
        .from('fotos_publicas_view')
        .select('trabajo_id, storage_path, etapa')
        .inFilter('trabajo_id', trabajoIds);
    if (fotos.isEmpty) return const {};
    final rutas = [for (final f in fotos) f['storage_path'] as String];
    final firmadas = await _client.storage
        .from('evidencias')
        .createSignedUrls(rutas, vigenciaFirmaSeg);
    final porRuta = {for (final s in firmadas) s.path: s.signedUrl};
    final resultado = <String, List<String>>{};
    for (final f in fotos) {
      final url = porRuta[f['storage_path']];
      if (url != null) (resultado[f['trabajo_id'] as String] ??= []).add(url);
    }
    return resultado;
  }

  /// Búsqueda paginada por oficio/colonia vía RPC.
  Future<List<PerfilPublico>> buscar({
    String? oficio,
    String? colonia,
    int pagina = 0,
  }) async {
    // GET (la función es STABLE): así el Service Worker puede cachear la
    // búsqueda con Stale-While-Revalidate y el directorio funciona sin red.
    // Los filtros nulos se omiten (en GET irían como el texto "null").
    final filas = await _client.rpc<List<dynamic>>(
      'buscar_maestros',
      get: true,
      params: {
        'p_oficio': ?oficio,
        if (colonia != null && colonia.trim().isNotEmpty)
          'p_colonia': colonia.trim(),
        'p_limite': 20,
        'p_offset': pagina * 20,
      },
    );
    return [for (final f in filas) _desdeVista(f as Map<String, dynamic>)];
  }

  /// Canal Realtime Broadcast `perfil:<slug>`.
  Stream<void> verificaciones(String slug) {
    RealtimeChannel? canal;
    late final StreamController<void> ctrl;
    ctrl = StreamController<void>(
      onListen: () {
        canal = _client
            .channel('perfil:$slug')
            .onBroadcast(
              event: 'trabajo_verificado',
              callback: (_) => ctrl.add(null),
            )
            .subscribe();
      },
      onCancel: () async {
        if (canal != null) await _client.removeChannel(canal!);
      },
    );
    return ctrl.stream;
  }

  PerfilPublico _desdeVista(
    Map<String, dynamic> f, {
    List<TrabajoPublico> trabajos = const [],
    List<ResenaPublica> resenas = const [],
  }) {
    final foto = f['foto_path'] as String?;
    return PerfilPublico(
      slug: f['slug'] as String,
      nombre: f['nombre_publico'] as String,
      oficio: f['oficio'] as String?,
      colonia: f['colonia'] as String?,
      municipio: f['municipio'] as String?,
      fotoUrl: foto == null
          ? null
          : _client.storage.from('avatares').getPublicUrl(foto),
      bio: f['bio'] as String?,
      reputacion: (f['reputacion'] as num).toDouble(),
      numResenas: f['num_resenas'] as int,
      trabajosVerificados: f['trabajos_verificados'] as int,
      numAvales: f['num_avales'] as int,
      insigniaAvalado: f['insignia_avalado'] as bool,
      verificado: f['verificado'] as bool,
      miembroDesde: DateTime.parse(f['miembro_desde'] as String),
      trabajos: trabajos,
      resenas: resenas,
      aceptaWhatsapp: f['acepta_whatsapp'] as bool? ?? false,
    );
  }
}

/// Repositorio con estrategia **Stale-While-Revalidate** (espejo en Dart de
/// la estrategia del Service Worker):
/// 1. Emite la copia de IndexedDB al instante (perfil visible en < 100 ms).
/// 2. Pide la versión fresca a la red, la guarda y la emite.
/// 3. Si la red falla, la copia queda visible marcada como `obsoleto`.
class PerfilRepositoryImpl implements PerfilRepository {
  /// Crea el repositorio.
  const PerfilRepositoryImpl(this._remoto, this._cache);

  final PerfilRemoteDataSource _remoto;
  final PerfilCacheDataSource _cache;

  @override
  Stream<EstadoPerfil> observar(String slug) async* {
    final enCache = _cache.leer(slug);
    if (enCache != null) yield PerfilDisponible(enCache, obsoleto: true);
    try {
      final fresco = await _remoto.obtener(slug);
      if (fresco == null) {
        await _cache.borrar(slug);
        yield const PerfilNoEncontrado();
        return;
      }
      await _cache.guardar(fresco);
      yield PerfilDisponible(fresco, obsoleto: false);
    } on Object {
      if (enCache == null) yield const PerfilSinDatos();
    }
  }

  @override
  Stream<void> verificacionesEnVivo(String slug) =>
      _remoto.verificaciones(slug);

  @override
  Future<List<PerfilPublico>> buscar({
    String? oficio,
    String? colonia,
    int pagina = 0,
  }) => _remoto.buscar(oficio: oficio, colonia: colonia, pagina: pagina);
}
