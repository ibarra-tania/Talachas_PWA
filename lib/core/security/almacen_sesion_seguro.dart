import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Persistencia de la sesión de Supabase (JWT + refresh token) cifrada.
///
/// * Android: EncryptedSharedPreferences (llave en Android Keystore).
/// * iOS: Keychain con accesibilidad `first_unlock_this_device` (no se
///   restaura en otro dispositivo desde un respaldo).
/// * Web: `flutter_secure_storage` cifra con WebCrypto antes de guardar.
///
/// Reemplaza al `SharedPreferencesLocalStorage` por defecto, que guarda el
/// token en texto plano.
class AlmacenSesionSeguro extends LocalStorage {
  /// Crea el almacén. Se puede inyectar [storage] en pruebas.
  AlmacenSesionSeguro({FlutterSecureStorage? storage})
    : _storage = storage ?? almacenSeguroPorDefecto;

  /// Configuración común del Keystore / Keychain (la comparte [BovedaSesion]).
  static const almacenSeguroPorDefecto = FlutterSecureStorage(
    // v10: cifrado propio respaldado por Android Keystore (migra solo los datos de v9).
    aOptions: AndroidOptions(),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  /// Llave bajo la que se guarda la sesión (la misma en primer y segundo plano).
  static const llave = 'talachas.supabase.session';
  static const _llave = llave;
  final FlutterSecureStorage _storage;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> hasAccessToken() => _storage.containsKey(key: _llave);

  @override
  Future<String?> accessToken() => _storage.read(key: _llave);

  @override
  Future<void> persistSession(String persistSessionString) =>
      _storage.write(key: _llave, value: persistSessionString);

  @override
  Future<void> removePersistedSession() => _storage.delete(key: _llave);
}
