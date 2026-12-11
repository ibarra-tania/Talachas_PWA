import 'dart:convert';

import 'package:hive_ce/hive.dart';

import '../domain/perfil_publico.dart';

/// Caché local de perfiles públicos.
///
/// En la PWA, Hive CE persiste en **IndexedDB**; en móvil, en archivos del
/// sandbox. Se guarda JSON (sin adaptadores generados) con la hora de guardado
/// para poder expirar entradas viejas.
class PerfilCacheDataSource {
  /// Crea el datasource sobre una caja abierta.
  const PerfilCacheDataSource(
    this._caja, {
    this.vigencia = const Duration(days: 7),
  });

  /// Nombre de la caja.
  static const nombreCaja = 'perfiles_publicos';

  final Box<String> _caja;

  /// Tiempo tras el cual una entrada se descarta.
  final Duration vigencia;

  /// Abre la caja (llamar tras `Hive.initFlutter()`).
  static Future<PerfilCacheDataSource> abrir() async =>
      PerfilCacheDataSource(await Hive.openBox<String>(nombreCaja));

  /// Lee el perfil si existe y no expiró.
  PerfilPublico? leer(String slug, {DateTime? ahora}) {
    final crudo = _caja.get(slug);
    if (crudo == null) return null;
    try {
      final j = jsonDecode(crudo) as Map<String, dynamic>;
      final guardado = DateTime.parse(j['guardado_en'] as String);
      if ((ahora ?? DateTime.now()).difference(guardado) > vigencia)
        return null;
      return PerfilPublico.fromJson(j['perfil'] as Map<String, dynamic>);
    } on Object {
      return null; // entrada corrupta o de un esquema anterior
    }
  }

  /// Guarda el perfil.
  Future<void> guardar(PerfilPublico perfil, {DateTime? ahora}) => _caja.put(
    perfil.slug,
    jsonEncode({
      'guardado_en': (ahora ?? DateTime.now()).toIso8601String(),
      'perfil': perfil.toJson(),
    }),
  );

  /// Borra un perfil (p. ej. si el maestro eliminó su cuenta).
  Future<void> borrar(String slug) => _caja.delete(slug);
}
