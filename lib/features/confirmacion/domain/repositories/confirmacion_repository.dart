import '../../../../core/error/result.dart';
import '../entities/confirmacion_qr.dart';

/// Contrato de confirmación antifraude por QR / OTP (HU-05) y reseñas (HU-06).
abstract interface class ConfirmacionRepository {
  /// Genera (o rota) el QR del trabajo. Requiere que el trabajo ya esté en la nube.
  Future<Result<ConfirmacionQr>> generar(String trabajoId);

  /// Emite la hora de confirmación en cuanto el cliente confirma (Realtime).
  Stream<DateTime> observarConfirmacion(String trabajoId);

  /// Confirma con el token del QR. En web, sin red, se encola para Background Sync.
  Future<Result<RespuestaConfirmacion>> confirmarConToken(String token);

  /// Confirma con el OTP de 6 dígitos del maestro identificado por [slug].
  Future<Result<RespuestaConfirmacion>> confirmarConOtp({
    required String slug,
    required String otp,
  });

  /// Publica la reseña de un trabajo que el cliente confirmó.
  /// RLS (`resena_con_confirmacion`) la rechaza si no hay confirmación propia.
  Future<Result<void>> publicarResena({
    required String trabajoId,
    required int calificacion,
    String? comentario,
  });
}
