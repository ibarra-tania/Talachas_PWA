import '../../../../core/error/failures.dart';
import '../../../../core/error/result.dart';
import '../entities/confirmacion_qr.dart';
import '../repositories/confirmacion_repository.dart';

/// Caso de uso (maestro): obtener el QR temporal de un trabajo ya sincronizado.
class GenerarQrConfirmacion {
  /// Crea el caso de uso.
  const GenerarQrConfirmacion(this._repo);

  final ConfirmacionRepository _repo;

  /// Ejecuta. Rechaza ids que no sean UUID antes de ir a la red.
  Future<Result<ConfirmacionQr>> call(String trabajoId) async {
    if (!RegExp(r'^[0-9a-f-]{36}$').hasMatch(trabajoId)) {
      return const Err(ValidationFailure('Trabajo inválido.'));
    }
    return _repo.generar(trabajoId);
  }
}

/// Caso de uso (cliente): confirmar un servicio con QR o con OTP.
class ConfirmarServicio {
  /// Crea el caso de uso.
  const ConfirmarServicio(this._repo);

  final ConfirmacionRepository _repo;

  /// Confirma con el token leído del QR (o de la URL).
  Future<Result<RespuestaConfirmacion>> conToken(String token) {
    final t = token.trim().toLowerCase();
    if (!ConfirmacionQr.formatoToken.hasMatch(t)) {
      return Future.value(
        const Ok(RespuestaConfirmacion(ResultadoConfirmacion.invalido)),
      );
    }
    return _repo.confirmarConToken(t);
  }

  /// Confirma con el código de 6 dígitos.
  Future<Result<RespuestaConfirmacion>> conOtp({
    required String slug,
    required String otp,
  }) {
    final o = otp.replaceAll(RegExp(r'\s'), '');
    if (!ConfirmacionQr.formatoOtp.hasMatch(o)) {
      return Future.value(
        const Err(ValidationFailure('El código tiene 6 dígitos.')),
      );
    }
    return _repo.confirmarConOtp(slug: slug, otp: o);
  }
}

/// Caso de uso (cliente): reseñar un trabajo confirmado.
class PublicarResena {
  /// Crea el caso de uso.
  const PublicarResena(this._repo);

  final ConfirmacionRepository _repo;

  /// Ejecuta con validación de rango y longitud.
  Future<Result<void>> call({
    required String trabajoId,
    required int calificacion,
    String? comentario,
  }) {
    if (calificacion < 1 || calificacion > 5) {
      return Future.value(
        const Err(ValidationFailure('Elige de 1 a 5 estrellas.')),
      );
    }
    final c = comentario?.trim();
    if (c != null && c.length > 1000) {
      return Future.value(
        const Err(ValidationFailure('Máximo 1000 caracteres.')),
      );
    }
    return _repo.publicarResena(
      trabajoId: trabajoId,
      calificacion: calificacion,
      comentario: c,
    );
  }
}
