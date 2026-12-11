import 'package:flutter/material.dart';
import 'package:hive_ce/hive.dart';

/// Preferencia de tema (sistema, claro u oscuro) guardada en el dispositivo.
///
/// Por omisión sigue al sistema. En el teléfono, el maestro puede forzar el
/// claro para leer a pleno sol.
class PreferenciaTema extends ValueNotifier<ThemeMode> {
  PreferenciaTema._(this._caja) : super(_leer(_caja.get(_llave)));

  /// Abre la caja y crea la preferencia (llamar tras `Hive.initFlutter()`).
  static Future<PreferenciaTema> abrir() async =>
      PreferenciaTema._(await Hive.openBox<String>('ajustes'));

  static const _llave = 'tema';
  final Box<String> _caja;

  static ThemeMode _leer(String? v) => ThemeMode.values.firstWhere(
    (m) => m.name == v,
    orElse: () => ThemeMode.system,
  );

  /// Cambia y guarda el modo.
  Future<void> cambiar(ThemeMode modo) async {
    value = modo;
    await _caja.put(_llave, modo.name);
  }
}
