import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/error/mapeo_errores.dart';
import '../../core/error/result.dart';

/// Versión del aviso de privacidad (tabla `aviso_privacidad_versiones`).
class AvisoPrivacidad extends Equatable {
  /// Crea el aviso.
  const AvisoPrivacidad({
    required this.id,
    required this.version,
    required this.titulo,
    required this.contenido,
  });

  /// Id.
  final String id;

  /// Versión AAAA.MM.
  final String version;

  /// Título.
  final String titulo;

  /// Texto en Markdown.
  final String contenido;

  @override
  List<Object?> get props => [id, version];
}

/// Decisión granular del usuario (LFPDPPP: finalidades separables).
class Consentimiento extends Equatable {
  /// Crea la decisión.
  const Consentimiento({
    required this.publicarFotos,
    required this.mostrarColonia,
    required this.contactoEmpresas,
    this.contactoWhatsapp = false,
  });

  /// Mostrar fotos de trabajos en el perfil público.
  final bool publicarFotos;

  /// Mostrar colonia.
  final bool mostrarColonia;

  /// Aparecer ante empresas.
  final bool contactoEmpresas;

  /// Mostrar el botón "Contactar por WhatsApp" en el perfil público. Al
  /// pulsarlo, el cliente verá el número en WhatsApp (nunca en la página).
  final bool contactoWhatsapp;

  @override
  List<Object?> get props => [
    publicarFotos,
    mostrarColonia,
    contactoEmpresas,
    contactoWhatsapp,
  ];
}

/// Aviso de privacidad dinámico y consentimiento versionado (HU-02).
///
/// La base de datos es la autoridad: las políticas RLS de `trabajos`,
/// `fotos_trabajo` y Storage exigen `tiene_consentimiento_vigente()`, así que
/// aunque alguien salte esta pantalla, el servidor rechaza sus datos.
class PrivacidadRepository {
  /// Crea el repositorio.
  const PrivacidadRepository(this._client);

  final SupabaseClient _client;

  /// Aviso vigente (publicado más reciente).
  Future<Result<AvisoPrivacidad>> avisoVigente() async {
    try {
      final f = await _client
          .from('aviso_privacidad_versiones')
          .select('id, version, titulo, contenido_md')
          .lte('vigente_desde', DateTime.now().toUtc().toIso8601String())
          .order('vigente_desde', ascending: false)
          .limit(1)
          .single();
      return Ok(
        AvisoPrivacidad(
          id: f['id'] as String,
          version: f['version'] as String,
          titulo: f['titulo'] as String,
          contenido: f['contenido_md'] as String,
        ),
      );
    } on Object catch (e) {
      return Err(mapearError(e));
    }
  }

  /// `true` si el usuario debe (re)aceptar el aviso: nunca lo aceptó o se
  /// publicó una versión nueva desde su última decisión.
  Future<Result<bool>> requiereAceptacion() async {
    try {
      final vigente = await _client.rpc<bool>('tiene_consentimiento_vigente');
      return Ok(!vigente);
    } on Object catch (e) {
      return Err(mapearError(e));
    }
  }

  /// Última decisión registrada por el usuario, o `null` si nunca decidió.
  ///
  /// Sirve para que la pantalla de privacidad muestre lo que el usuario
  /// eligió, en vez de valores por defecto que lo harían cambiar sin querer.
  Future<Result<Consentimiento?>> consentimientoActual() async {
    try {
      final f = await _client
          .from('consentimientos')
          .select(
            'publicar_fotos, mostrar_colonia, contacto_empresas, contacto_whatsapp',
          )
          .order('aceptado_at', ascending: false)
          .limit(1)
          .maybeSingle();
      if (f == null) return const Ok(null);
      return Ok(
        Consentimiento(
          publicarFotos: f['publicar_fotos'] as bool,
          mostrarColonia: f['mostrar_colonia'] as bool,
          contactoEmpresas: f['contacto_empresas'] as bool,
          contactoWhatsapp: f['contacto_whatsapp'] as bool? ?? false,
        ),
      );
    } on Object catch (e) {
      return Err(mapearError(e));
    }
  }

  /// Registra la decisión (fila nueva e inmutable; la hora la pone el servidor).
  Future<Result<void>> registrar(
    AvisoPrivacidad aviso,
    Consentimiento c,
  ) async {
    try {
      await _client.from('consentimientos').insert({
        'aviso_version_id': aviso.id,
        'publicar_fotos': c.publicarFotos,
        'mostrar_colonia': c.mostrarColonia,
        'contacto_empresas': c.contactoEmpresas,
        'contacto_whatsapp': c.contactoWhatsapp,
        'plataforma': kIsWeb
            ? 'web'
            : defaultTargetPlatform == TargetPlatform.iOS
            ? 'ios'
            : 'android',
      });
      return const Ok(null);
    } on Object catch (e) {
      return Err(mapearError(e));
    }
  }
}
