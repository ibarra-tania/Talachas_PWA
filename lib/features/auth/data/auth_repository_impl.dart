import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/error/failures.dart';
import '../../../core/error/mapeo_errores.dart';
import '../../../core/error/result.dart';
import '../domain/auth_repository.dart';

/// Implementación con Supabase Auth (PKCE).
class AuthRepositoryImpl implements AuthRepository {
  /// Crea el repositorio.
  const AuthRepositoryImpl(this._client);

  final SupabaseClient _client;

  static final _e164Mx = RegExp(r'^\+52\d{10}$');

  @override
  bool get autenticado => _client.auth.currentSession != null;

  @override
  String? get uid => _client.auth.currentUser?.id;

  @override
  Stream<String?> get cambiosDeToken => _client.auth.onAuthStateChange.map((e) => e.session?.accessToken);

  @override
  Future<Result<void>> enviarOtpSms(String telefonoE164) async {
    if (!_e164Mx.hasMatch(telefonoE164)) {
      return const Err(ValidationFailure('Escribe tu celular a 10 dígitos.'));
    }
    return _intentar(() => _client.auth.signInWithOtp(phone: telefonoE164, data: {'rol': 'trabajador'}));
  }

  @override
  Future<Result<void>> verificarOtpSms({required String telefonoE164, required String codigo}) =>
      _intentar(() => _client.auth.verifyOTP(type: OtpType.sms, phone: telefonoE164, token: codigo));

  @override
  Future<Result<void>> enviarEnlaceCorreo({required String correo, required Uri redireccion}) =>
      _intentar(() => _client.auth.signInWithOtp(
            email: correo.trim(),
            emailRedirectTo: kIsWeb ? redireccion.toString() : null,
            data: {'rol': 'cliente'},
          ));

  @override
  Future<void> cerrarSesion() => _client.auth.signOut();

  @override
  Future<Result<void>> eliminarCuenta() async {
    final r = await _intentar(() => _client.functions.invoke('eliminar-cuenta', body: {'confirmacion': 'ELIMINAR'}));
    if (r.isOk) await _client.auth.signOut();
    return r;
  }

  Future<Result<void>> _intentar(Future<Object?> Function() f) async {
    try {
      await f();
      return const Ok(null);
    } on Object catch (e) {
      return Err(mapearError(e));
    }
  }
}
