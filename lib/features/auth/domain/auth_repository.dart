import '../../../core/error/result.dart';

/// Tipo de cuenta que se elige al registrarse.
enum RolCuenta {
  /// Busca maestros, pide cotizaciones y confirma trabajos.
  cliente('cliente'),

  /// Registra trabajos y tiene perfil público.
  trabajador('trabajador');

  const RolCuenta(this.valor);

  /// Valor del enum `rol_usuario` en la BD.
  final String valor;

  /// Lee el valor de la BD (empresa/administrador se tratan como cliente en la UI).
  static RolCuenta desde(String? v) => v == 'trabajador' ? trabajador : cliente;
}

/// Resultado del registro con correo.
enum ResultadoRegistro {
  /// El proyecto no exige confirmar el correo: ya hay sesión.
  sesionIniciada,

  /// Supabase envió un enlace de confirmación; aún no hay sesión.
  confirmarCorreo,
}

/// Contrato de autenticación.
///
/// * Maestros en el teléfono: OTP por SMS (HU-01). El teléfono vive solo en `auth.users`.
/// * Web: correo y contraseña (con recuperación), o el mismo OTP por SMS
///   para quien se registró desde la app.
abstract interface class AuthRepository {
  /// `true` si hay sesión activa.
  bool get autenticado;

  /// Id del usuario actual.
  String? get uid;

  /// Correo de la cuenta (null si entró con celular).
  String? get correo;

  /// Cambios de sesión (login, logout, refresh).
  Stream<String?> get cambiosDeToken;

  /// Emite cuando la persona abrió el enlace de "restablecer contraseña".
  Stream<void> get recuperacionAbierta;

  /// Envía un OTP por SMS a [telefonoE164] (formato `+52…`).
  Future<Result<void>> enviarOtpSms(String telefonoE164);

  /// Verifica el OTP de 6 dígitos y crea la sesión.
  Future<Result<void>> verificarOtpSms({
    required String telefonoE164,
    required String codigo,
  });

  /// Envía un enlace mágico a [correo] que regresa a [redireccion].
  Future<Result<void>> enviarEnlaceCorreo({
    required String correo,
    required Uri redireccion,
  });

  /// Entra con correo y contraseña.
  Future<Result<void>> entrarConCorreo({
    required String correo,
    required String contrasena,
  });

  /// Crea la cuenta. [redireccion] es a donde vuelve el enlace de confirmación.
  Future<Result<ResultadoRegistro>> registrar({
    required String correo,
    required String contrasena,
    required String nombre,
    required RolCuenta rol,
    required Uri redireccion,
  });

  /// Envía el enlace para restablecer la contraseña.
  Future<Result<void>> enviarRecuperacion({
    required String correo,
    required Uri redireccion,
  });

  /// Cambia la contraseña de la sesión actual (también tras abrir el enlace).
  Future<Result<void>> cambiarContrasena(String nueva);

  /// Cierra la sesión y borra el token del almacén seguro.
  Future<void> cerrarSesion();

  /// Elimina la cuenta de forma total (HU-12).
  Future<Result<void>> eliminarCuenta();
}
