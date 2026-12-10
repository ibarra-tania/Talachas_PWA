import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive_ce/hive.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/error/failures.dart';
import '../../../core/error/mapeo_errores.dart';
import '../../../core/error/result.dart';
import '../../auth/domain/auth_repository.dart';
import '../domain/mi_perfil.dart';

/// Perfil propio: lectura y edición de la fila `perfiles` del usuario.
///
/// * RLS (`perfil_dueno_lee` / `perfil_dueno_edita`) garantiza que solo se
///   lee y edita la fila propia; el GRANT de UPDATE se limita a columnas
///   editables (nunca `rol` ni `slug`). El rol cambia con el RPC `elegir_rol`.
/// * Expone [actual] como [ValueListenable] para que Inicio, Perfil y la
///   cuenta web se actualicen juntos tras guardar.
/// * Guarda la última copia en Hive para mostrarla sin señal.
class MiPerfilRepository {
  /// Crea el repositorio.
  MiPerfilRepository(this._client, this._caja) {
    final crudo = _caja.get(_llave);
    if (crudo != null) {
      try {
        _actual.value = MiPerfil.fromJson(
          jsonDecode(crudo) as Map<String, dynamic>,
        );
      } on Object {
        // copia corrupta: se ignora y se recarga del servidor
      }
    }
  }

  /// Nombre de la caja de Hive.
  static const nombreCaja = 'mi_perfil';
  static const _llave = 'perfil';
  static const _bucket = 'avatares';

  /// Abre la caja (llamar tras `Hive.initFlutter()`).
  static Future<Box<String>> abrirCaja() => Hive.openBox<String>(nombreCaja);

  final SupabaseClient _client;
  final Box<String> _caja;
  final _actual = ValueNotifier<MiPerfil?>(null);

  /// Último perfil conocido (puede venir de la caché).
  ValueListenable<MiPerfil?> get actual => _actual;

  /// URL pública de la foto (bucket `avatares`), o `null` si no tiene.
  String? urlFoto(MiPerfil? p) => p?.fotoPath == null
      ? null
      : _client.storage.from(_bucket).getPublicUrl(p!.fotoPath!);

  /// Descarga el perfil del servidor y actualiza [actual].
  Future<Result<MiPerfil>> refrescar() async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return Err(mapearError(const AuthException('Sin sesión')));
    try {
      final fila = await _client
          .from('perfiles')
          .select(MiPerfil.columnas)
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
    String? limpio(String? s) =>
        (s == null || s.trim().isEmpty) ? null : s.trim();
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
          .select(MiPerfil.columnas)
          .single();
      return Ok(await _guardar(MiPerfil.fromJson(fila)));
    } on Object catch (e) {
      return Err(mapearError(e));
    }
  }

  /// Cambia entre maestro y cliente (RPC `elegir_rol`).
  Future<Result<MiPerfil>> cambiarRol(RolCuenta rol) async {
    try {
      await _client.rpc<void>('elegir_rol', params: {'p_rol': rol.valor});
      return await refrescar();
    } on Object catch (e) {
      return Err(mapearError(e));
    }
  }

  /// Sube la foto ya comprimida (WebP/JPEG ≤ 500 KB) y reemplaza la anterior.
  ///
  /// El nombre cambia en cada subida para que la CDN no sirva la foto vieja.
  Future<Result<MiPerfil>> subirFoto(Uint8List datos, String tipo) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return Err(mapearError(const AuthException('Sin sesión')));
    if (datos.lengthInBytes > 512000)
      return const Err(ValidationFailure('La foto supera 500 KB.'));
    final extension = switch (tipo) {
      'image/webp' => 'webp',
      'image/png' => 'png',
      _ => 'jpg',
    };
    final ruta =
        '$uid/foto-${DateTime.now().millisecondsSinceEpoch}.$extension';
    final anterior = _actual.value?.fotoPath;
    try {
      await _client.storage
          .from(_bucket)
          .uploadBinary(
            ruta,
            datos,
            fileOptions: FileOptions(
              contentType: tipo,
              cacheControl: '31536000',
              upsert: false,
            ),
          );
      final fila = await _client
          .from('perfiles')
          .update({'foto_path': ruta})
          .eq('id', uid)
          .select(MiPerfil.columnas)
          .single();
      if (anterior != null && anterior != ruta) {
        // Si falla, solo queda un archivo huérfano en su carpeta: no bloquea.
        try {
          await _client.storage.from(_bucket).remove([anterior]);
        } on Object {
          // se ignora
        }
      }
      return Ok(await _guardar(MiPerfil.fromJson(fila)));
    } on Object catch (e) {
      return Err(mapearError(e));
    }
  }

  /// Quita la foto del perfil.
  Future<Result<MiPerfil>> quitarFoto() async {
    final uid = _client.auth.currentUser?.id;
    final anterior = _actual.value?.fotoPath;
    if (uid == null) return Err(mapearError(const AuthException('Sin sesión')));
    try {
      final fila = await _client
          .from('perfiles')
          .update({'foto_path': null})
          .eq('id', uid)
          .select(MiPerfil.columnas)
          .single();
      if (anterior != null)
        await _client.storage.from(_bucket).remove([anterior]);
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
