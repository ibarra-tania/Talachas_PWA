import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/error/failures.dart';
import '../../../core/error/mapeo_errores.dart';
import '../../../core/error/result.dart';
import '../../../core/util/telefono.dart';
import '../domain/direccion.dart';

/// Datos privados de la cuenta: teléfono de WhatsApp y direcciones guardadas.
///
/// Todo pasa por RLS de dueño (`contactos_privados`, `direcciones`); nada de
/// esto aparece en vistas públicas.
class CuentaRepository {
  /// Crea el repositorio.
  const CuentaRepository(this._client);

  final SupabaseClient _client;

  String? get _uid => _client.auth.currentUser?.id;

  Err<T> _sinSesion<T>() => Err(mapearError(const AuthException('Sin sesión')));

  // ---------------------------------------------------------------------------
  // Teléfono de WhatsApp
  // ---------------------------------------------------------------------------

  /// Teléfono guardado en E.164, o el del acceso por SMS si nunca guardó otro.
  Future<Result<String?>> telefonoWhatsapp() async {
    final uid = _uid;
    if (uid == null) return _sinSesion();
    try {
      final fila = await _client
          .from('contactos_privados')
          .select('telefono_whatsapp')
          .eq('usuario_id', uid)
          .maybeSingle();
      final guardado = fila?['telefono_whatsapp'] as String?;
      if (guardado != null) return Ok(guardado);
      final deAcceso = _client.auth.currentUser?.phone;
      return Ok((deAcceso == null || deAcceso.isEmpty) ? null : normalizarTelefono('+$deAcceso'));
    } on Object catch (e) {
      return Err(mapearError(e));
    }
  }

  /// Guarda (o borra, si [entrada] está vacía) el teléfono de WhatsApp.
  Future<Result<String?>> guardarTelefono(String entrada) async {
    final uid = _uid;
    if (uid == null) return _sinSesion();
    final e164 = entrada.trim().isEmpty ? null : normalizarTelefono(entrada);
    if (entrada.trim().isNotEmpty && e164 == null) {
      return Err(ValidationFailure(validarTelefono(entrada)!));
    }
    try {
      await _client.from('contactos_privados').upsert({'usuario_id': uid, 'telefono_whatsapp': e164});
      return Ok(e164);
    } on Object catch (e) {
      return Err(mapearError(e));
    }
  }

  // ---------------------------------------------------------------------------
  // Direcciones
  // ---------------------------------------------------------------------------

  /// Direcciones del usuario: la predeterminada primero, luego por antigüedad.
  Future<Result<List<Direccion>>> direcciones() async {
    final uid = _uid;
    if (uid == null) return _sinSesion();
    try {
      final filas = await _client
          .from('direcciones')
          .select(Direccion.columnas)
          .eq('usuario_id', uid)
          .order('predeterminada', ascending: false)
          .order('created_at');
      return Ok([for (final f in filas) Direccion.fromJson(f)]);
    } on Object catch (e) {
      return Err(mapearError(e));
    }
  }

  /// Crea o actualiza [d] (según tenga `id`).
  Future<Result<Direccion>> guardarDireccion(Direccion d) async {
    if (_uid == null) return _sinSesion();
    try {
      final fila = d.id == null
          ? await _client.from('direcciones').insert(d.toJson()).select(Direccion.columnas).single()
          : await _client.from('direcciones').update(d.toJson()).eq('id', d.id!).select(Direccion.columnas).single();
      return Ok(Direccion.fromJson(fila));
    } on Object catch (e) {
      return Err(mapearError(e));
    }
  }

  /// Borra la dirección [id]. Si era la predeterminada, el servidor elige otra.
  Future<Result<void>> borrarDireccion(String id) async {
    if (_uid == null) return _sinSesion();
    try {
      await _client.from('direcciones').delete().eq('id', id);
      return const Ok(null);
    } on Object catch (e) {
      return Err(mapearError(e));
    }
  }

  /// Marca [id] como predeterminada (cambio atómico en el servidor).
  Future<Result<void>> marcarPredeterminada(String id) async {
    if (_uid == null) return _sinSesion();
    try {
      await _client.rpc<void>('marcar_direccion_predeterminada', params: {'p_id': id});
      return const Ok(null);
    } on Object catch (e) {
      return Err(mapearError(e));
    }
  }

  // ---------------------------------------------------------------------------
  // Suscripciones Web Push (VAPID)
  // ---------------------------------------------------------------------------

  /// Guarda o actualiza la suscripción Web Push del dispositivo actual.
  Future<Result<void>> guardarSuscripcionPush({
    required String endpoint,
    required String p256dh,
    required String auth,
    String plataforma = 'web',
  }) async {
    final uid = _uid;
    if (uid == null) return _sinSesion();
    try {
      await _client
          .from('push_suscripciones')
          .upsert(
            {
              'usuario_id': uid,
              'endpoint': endpoint,
              'p256dh': p256dh,
              'auth': auth,
              'plataforma': plataforma,
              // DO NOTHING y no DO UPDATE: `authenticated` solo tiene select/insert/delete
              // en esta tabla (0004_rls). Un mismo endpoint conserva sus llaves, así que
              // repetir la suscripción no tiene nada que actualizar.
            },
            onConflict: 'endpoint',
            ignoreDuplicates: true,
          );
      return const Ok(null);
    } on Object catch (e) {
      return Err(mapearError(e));
    }
  }

  /// Elimina una suscripción Web Push del usuario autenticado.
  Future<Result<void>> eliminarSuscripcionPush(String endpoint) async {
    final uid = _uid;
    if (uid == null) return _sinSesion();
    try {
      await _client.from('push_suscripciones').delete().eq('usuario_id', uid).eq('endpoint', endpoint);
      return const Ok(null);
    } on Object catch (e) {
      return Err(mapearError(e));
    }
  }
}
