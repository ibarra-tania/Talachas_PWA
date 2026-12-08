import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive_ce/hive.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/error/mapeo_errores.dart';
import '../../../core/error/result.dart';
import '../domain/mi_perfil.dart';

/// Perfil propio: lectura y edición de la fila `perfiles` del usuario.
///
/// * RLS (`perfil_dueno_lee` / `perfil_dueno_edita`) garantiza que solo se
///   lee y edita la fila propia; el GRANT de UPDATE se limita a columnas
///   editables (nunca `rol` ni `slug`).
/// * Expone [actual] como [ValueListenable] para que Inicio y Perfil se
///   actualicen juntos tras guardar.
/// * Guarda la última copia en Hive para mostrarla sin señal.
class MiPerfilRepository {
  /// Crea el repositorio.
  MiPerfilRepository(this._client, this._caja) {
    final crudo = _caja.get(_llave);
    if (crudo != null) {
      try {
        _actual.value = MiPerfil.fromJson(jsonDecode(crudo) as Map<String, dynamic>);
      } on Object {
        // copia corrupta: se ignora y se recarga del servidor
      }
    }
  }

  /// Nombre de la caja de Hive.
  static const nombreCaja = 'mi_perfil';
  static const _llave = 'perfil';

  /// Abre la caja (llamar tras `Hive.initFlutter()`).
  static Future<Box<String>> abrirCaja() => Hive.openBox<String>(nombreCaja);

  final SupabaseClient _client;
  final Box<String> _caja;
  final _actual = ValueNotifier<MiPerfil?>(null);

  /// Último perfil conocido (puede venir de la caché).
  ValueListenable<MiPerfil?> get actual => _actual;

  /// Descarga el perfil del servidor y actualiza [actual].
  Future<Result<MiPerfil>> refrescar() async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return Err(mapearError(const AuthException('Sin sesión')));
    try {
      final fila = await _client
          .from('perfiles')
          .select('id, slug, nombre_publico, oficio, colonia, municipio, bio')
          .eq('id', uid)
          .single();
      return Ok(await _guardar(MiPerfil.fromJson(fila)));
    } on Object catch (e) {
      return Err(mapearError(e));
    }
  }

  /// Actualiza los campos editables. Las cadenas vacías se guardan como `null`.
  Future<Result<MiPerfil>> actualizar({
    required String nombre,
    String? oficio,
    String? colonia,
    String? municipio,
    String? bio,
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return Err(mapearError(const AuthException('Sin sesión')));
    String? limpio(String? s) => (s == null || s.trim().isEmpty) ? null : s.trim();
    try {
      final fila = await _client
          .from('perfiles')
          .update({
            'nombre_publico': nombre.trim(),
            'oficio': oficio,
            'colonia': limpio(colonia),
            'municipio': limpio(municipio),
            'bio': limpio(bio),
          })
          .eq('id', uid)
          .select('id, slug, nombre_publico, oficio, colonia, municipio, bio')
          .single();
      return Ok(await _guardar(MiPerfil.fromJson(fila)));
    } on Object catch (e) {
      return Err(mapearError(e));
    }
  }

  /// Olvida la copia local (al cerrar sesión).
  Future<void> limpiar() async {
    _actual.value = null;
    await _caja.delete(_llave);
  }

  Future<MiPerfil> _guardar(MiPerfil p) async {
    _actual.value = p;
    await _caja.put(_llave, jsonEncode(p.toJson()));
    return p;
  }
}
