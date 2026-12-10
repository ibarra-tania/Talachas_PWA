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
  String? get correo {
    final c = _client.auth.currentUser?.email;
    return (c == null || c.isEmpty) ? null : c;
  }

  @override
  Stream<String?> get cambiosDeToken =>
      _client.auth.onAuthStateChange.map((e) => e.session?.accessToken);

  @override
  Stream<void> get recuperacionAbierta => _client.auth.onAuthStateChange.where(
    (e) => e.event == AuthChangeEvent.passwordRecovery,
  );

  @override
  Future<Result<void>> enviarOtpSms(String telefonoE164) async {
    if (!_e164Mx.hasMatch(telefonoE164)) {
      return const Err(ValidationFailure('Escribe tu celular a 10 dígitos.'));
    }
    return _intentar(
      () => _client.auth.signInWithOtp(
        phone: telefonoE164,
        data: {'rol': 'trabajador'},
      ),
    );
  }

  @override
  Future<Result<void>> verificarOtpSms({
    required String telefonoE164,
    required String codigo,
  }) => _intentar(
    () => _client.auth.verifyOTP(
      type: OtpType.sms,
      phone: telefonoE164,
      token: codigo,
    ),
  );

  @override
  Future<Result<void>> enviarEnlaceCorreo({
    required String correo,
    required Uri redireccion,
  }) => _intentar(
    () => _client.auth.signInWithOtp(
      email: correo.trim(),
      emailRedirectTo: kIsWeb ? redireccion.toString() : null,
      data: {'rol': 'cliente'},
    ),
  );

  @override
  Future<Result<void>> entrarConCorreo({
    required String correo,
    required String contrasena,
  }) => _intentar(
    () => _client.auth.signInWithPassword(
      email: correo.trim(),
      password: contrasena,
    ),
  );

  @override
  Future<Result<ResultadoRegistro>> registrar({
    required String correo,
    required String contrasena,
    required String nombre,
    required RolCuenta rol,
    required Uri redireccion,
  }) async {
    try {
      final r = await _client.auth.signUp(
        email: correo.trim(),
        password: contrasena,
        emailRedirectTo: kIsWeb ? redireccion.toString() : null,
        // tg_crear_perfil() toma `rol` (solo trabajador/cliente) y `nombre`.
        data: {'rol': rol.valor, 'nombre': nombre.trim()},
      );
      // Con "Confirm email" activo y un correo ya registrado, Supabase responde
      // con un usuario sin identidades para no revelar que existe.
      if (r.user != null && (r.user!.identities?.isEmpty ?? false)) {
        return const Err(
          ValidationFailure(
            'Ya existe una cuenta con ese correo. Entra o recupera tu contraseña.',
          ),
        );
      }
      return Ok(
        r.session != null
            ? ResultadoRegistro.sesionIniciada
            : ResultadoRegistro.confirmarCorreo,
      );
    } on Object catch (e) {
      return Err(_mapear(e));
    }
  }

  @override
  Future<Result<void>> enviarRecuperacion({
    required String correo,
    required Uri redireccion,
  }) => _intentar(
    () => _client.auth.resetPasswordForEmail(
      correo.trim(),
      redirectTo: redireccion.toString(),
    ),
  );

  @override
  Future<Result<void>> cambiarContrasena(String nueva) =>
      _intentar(() => _client.auth.updateUser(UserAttributes(password: nueva)));

  @override
  Future<void> cerrarSesion() => _client.auth.signOut();

  @override
  Future<Result<void>> eliminarCuenta() async {
    final r = await _intentar(
      () => _client.functions.invoke(
        'eliminar-cuenta',
        body: {'confirmacion': 'ELIMINAR'},
      ),
    );
    if (r.isOk) await _client.auth.signOut();
    return r;
  }

  Future<Result<void>> _intentar(Future<Object?> Function() f) async {
    try {
      await f();
      return const Ok(null);
    } on Object catch (e) {
      return Err(_mapear(e));
    }
  }

  /// Los errores de acceso necesitan mensajes propios: "tu sesión expiró"
  /// (el genérico de [mapearError]) confunde a quien solo se equivocó de contraseña.
  static Failure _mapear(Object e) {
    if (e is AuthRetryableFetchException)
      return const NetworkFailure(
        'Sin conexión. Revisa tu internet e intenta de nuevo.',
      );
    if (e is! AuthException) return mapearError(e);
    final mensaje = switch (e.code) {
      'invalid_credentials' => 'El correo o la contraseña no coinciden.',
      'email_not_confirmed' =>
        'Falta confirmar tu correo. Abre el enlace que te enviamos.',
      'user_already_exists' || 'email_exists' =>
        'Ya existe una cuenta con ese correo. Entra o recupera tu contraseña.',
      'weak_password' => 'Esa contraseña es fácil de adivinar. Usa 8 caracteres o más, con letras y números.',
      'same_password' =>
        'La nueva contraseña debe ser distinta de la anterior.',
      'over_email_send_rate_limit' ||
      'over_request_rate_limit' ||
      'over_sms_send_rate_limit' =>
        'Demasiados intentos seguidos. Espera un minuto y vuelve a intentar.',
      'email_address_invalid' => 'Ese correo no es válido.',
      'signup_disabled' || 'email_provider_disabled' =>
        'El registro con correo está desactivado por ahora.',
      'otp_expired' ||
      'flow_state_expired' => 'El enlace o el código expiró. Pide uno nuevo.',
      'otp_disabled' || 'phone_provider_disabled' =>
        'La entrada con celular no está disponible por ahora.',
      'session_not_found' ||
      'refresh_token_not_found' => 'Tu sesión expiró. Vuelve a entrar.',
      _ => null,
    };
    if (mensaje != null) return ValidationFailure(mensaje, codigo: e.code);
    return e.statusCode == '400' || e.statusCode == '422'
        ? ValidationFailure(
            'No pudimos completar el acceso. Revisa los datos.',
            codigo: e.code,
          )
        : const AuthFailure();
  }
}
