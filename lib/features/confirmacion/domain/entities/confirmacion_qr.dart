import 'package:equatable/equatable.dart';

/// Código de confirmación de un trabajo (QR + OTP de respaldo).
///
/// Contrato del QR: `https://<PUBLIC_BASE_URL>/confirmar/<token>` donde
/// `token` son 32 caracteres hexadecimales (128 bits de entropía).
class ConfirmacionQr extends Equatable {
  /// Crea la confirmación.
  const ConfirmacionQr({
    required this.trabajoId,
    required this.token,
    required this.otp,
    required this.expiraEn,
  });

  /// Expresión regular del token.
  static final formatoToken = RegExp(r'^[0-9a-f]{32}$');

  /// Expresión regular del OTP.
  static final formatoOtp = RegExp(r'^\d{6}$');

  /// Trabajo a confirmar.
  final String trabajoId;

  /// Token de un solo uso (solo existe en claro en el teléfono del maestro).
  final String token;

  /// Código de 6 dígitos para clientes sin cámara.
  final String otp;

  /// Fin de la vigencia (48 h).
  final DateTime expiraEn;

  /// URL que codifica el QR.
  Uri enlace(String baseUrl) => Uri.parse('$baseUrl/confirmar/$token');

  /// Tiempo restante (nunca negativo).
  Duration restante(DateTime ahora) {
    final d = expiraEn.difference(ahora);
    return d.isNegative ? Duration.zero : d;
  }

  /// `true` si ya caducó.
  bool expirada(DateTime ahora) => !ahora.isBefore(expiraEn);

  @override
  List<Object?> get props => [trabajoId, token, otp, expiraEn];
}

/// Respuesta completa de la Edge Function `confirmar-servicio`.
class RespuestaConfirmacion extends Equatable {
  /// Crea la respuesta.
  const RespuestaConfirmacion(this.resultado, {this.trabajoId});

  /// Resultado de negocio.
  final ResultadoConfirmacion resultado;

  /// Trabajo confirmado (permite reseñarlo de inmediato).
  final String? trabajoId;

  /// Construye desde el JSON `{estado, trabajo_id}`.
  factory RespuestaConfirmacion.desdeJson(Map<String, dynamic> json) => RespuestaConfirmacion(
        ResultadoConfirmacion.desdeApi(json['estado'] as String? ?? ''),
        trabajoId: json['trabajo_id'] as String?,
      );

  @override
  List<Object?> get props => [resultado, trabajoId];
}

/// Resultado de confirmar (contrato de la Edge Function `confirmar-servicio`).
enum ResultadoConfirmacion {
  /// Confirmado ahora.
  confirmado('¡Listo! Confirmaste el trabajo.'),

  /// Ya lo habías confirmado tú (reintento idempotente).
  yaConfirmado('Ya habías confirmado este trabajo.'),

  /// Sin red: quedó guardado y se enviará solo (Background Sync).
  encolado('Sin conexión. Tu confirmación se enviará en cuanto vuelva la señal.'),

  /// Código inexistente.
  invalido('El código no es válido.'),

  /// El maestro intentó confirmarse a sí mismo.
  propio('No puedes confirmar tu propio trabajo.'),

  /// Otro cliente ya lo usó.
  usado('Este código ya fue usado.'),

  /// Pasaron más de 48 h.
  expirado('El código expiró. Pide al maestro uno nuevo.'),

  /// Demasiados intentos de OTP.
  bloqueado('Demasiados intentos. Pide al maestro un código nuevo.');

  const ResultadoConfirmacion(this.mensaje);

  /// Mensaje para el usuario.
  final String mensaje;

  /// `true` si el trabajo quedó (o quedará) confirmado.
  bool get exitoso => this == confirmado || this == yaConfirmado || this == encolado;

  /// Convierte el `estado` del backend.
  static ResultadoConfirmacion desdeApi(String estado) => switch (estado) {
        'confirmado' => confirmado,
        'ya_confirmado' => yaConfirmado,
        'propio' => propio,
        'usado' => usado,
        'expirado' => expirado,
        'bloqueado' => bloqueado,
        _ => invalido,
      };
}
