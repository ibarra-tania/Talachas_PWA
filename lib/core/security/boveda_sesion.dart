import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'almacen_sesion_seguro.dart';

/// Almacén de sesión de Supabase **atado a la biometría** (app nativa).
///
/// Los tokens viven cifrados en Keystore (Android) / Keychain (iOS). Si al
/// abrir la app el JWT guardado ya expiró, la bóveda **no se lo entrega a
/// Supabase** (`accessToken()` devuelve `null`) hasta que el usuario pase
/// huella / Face ID; entonces [desbloquear] lo libera y se llama a
/// `auth.recoverSession`, que usa el refresh token.
///
/// Efecto: alguien con el teléfono desbloqueado pero sin la huella del
/// maestro no puede renovar su sesión ni ver sus datos, aunque abra la app.
class BovedaSesion extends LocalStorage {
  /// Crea la bóveda. [storage] y [reloj] son inyectables para pruebas.
  BovedaSesion({FlutterSecureStorage? storage, DateTime Function()? reloj})
    : _storage = storage ?? AlmacenSesionSeguro.almacenSeguroPorDefecto,
      _reloj = reloj ?? DateTime.now;

  final FlutterSecureStorage _storage;
  final DateTime Function() _reloj;
  String? _sesion;
  bool _desbloqueada = false;

  /// `true` si hay una sesión guardada (vigente o no).
  bool get tieneSesion => _sesion != null;

  /// `true` si la sesión guardada expiró y aún no se verificó la identidad.
  bool get requiereBiometria =>
      _sesion != null && !_desbloqueada && sesionExpirada(_sesion!, _reloj());

  @override
  Future<void> initialize() async {
    _sesion = await _storage.read(key: AlmacenSesionSeguro.llave);
  }

  @override
  Future<bool> hasAccessToken() async => _sesion != null && !requiereBiometria;

  @override
  Future<String?> accessToken() async => requiereBiometria ? null : _sesion;

  @override
  Future<void> persistSession(String persistSessionString) async {
    _sesion = persistSessionString;
    await _storage.write(
      key: AlmacenSesionSeguro.llave,
      value: persistSessionString,
    );
  }

  @override
  Future<void> removePersistedSession() async {
    _sesion = null;
    _desbloqueada = false;
    await _storage.delete(key: AlmacenSesionSeguro.llave);
  }

  /// Libera la sesión tras una verificación biométrica exitosa.
  /// Devuelve el JSON para `auth.recoverSession` o `null` si no hay sesión.
  String? desbloquear() {
    _desbloqueada = true;
    return _sesion;
  }

  /// Vuelve a exigir biometría (p. ej. tras mucho tiempo en segundo plano).
  void bloquear() => _desbloqueada = false;

  /// `true` si el `expires_at` del JSON de sesión ya pasó. Un JSON ilegible
  /// se considera expirado (falla cerrado).
  static bool sesionExpirada(String json, DateTime ahora) {
    try {
      final expira = (jsonDecode(json) as Map<String, dynamic>)['expires_at'];
      if (expira is! num) return true;
      return !ahora.isBefore(
        DateTime.fromMillisecondsSinceEpoch(expira.toInt() * 1000),
      );
    } on Object {
      return true;
    }
  }
}
