import '../../../core/error/result.dart';

/// Contrato de autenticación.
///
/// * Trabajadores: OTP por SMS (HU-01). El teléfono vive solo en `auth.users`.
/// * Clientes: enlace mágico por correo (sin costo de SMS).
abstract interface class AuthRepository {
  /// `true` si hay sesión activa.
  bool get autenticado;

  /// Id del usuario actual.
  String? get uid;

  /// Cambios de sesión (login, logout, refresh).
  Stream<String?> get cambiosDeToken;

  /// Envía un OTP por SMS a [telefonoE164] (formato `+52…`).
  Future<Result<void>> enviarOtpSms(String telefonoE164);

  /// Verifica el OTP de 6 dígitos y crea la sesión.
  Future<Result<void>> verificarOtpSms({required String telefonoE164, required String codigo});

  /// Envía un enlace mágico a [correo] que regresa a [redireccion].
  Future<Result<void>> enviarEnlaceCorreo({required String correo, required Uri redireccion});

  /// Cierra la sesión y borra el token del almacén seguro.
  Future<void> cerrarSesion();

  /// Elimina la cuenta de forma total (HU-12).
  Future<Result<void>> eliminarCuenta();
}
