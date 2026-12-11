import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/error/result.dart';
import '../../domain/entities/confirmacion_qr.dart';
import '../../domain/usecases/casos_confirmacion.dart';

/// Fases del flujo del cliente.
enum FaseConfirmar {
  /// Esperando acción.
  inicial,

  /// Llamando al backend.
  enviando,

  /// Respuesta recibida.
  resuelto,

  /// Reseña publicada.
  resenado,
}

/// Estado de la confirmación del cliente.
final class ConfirmarState extends Equatable {
  /// Crea el estado.
  const ConfirmarState({
    this.fase = FaseConfirmar.inicial,
    this.respuesta,
    this.error,
  });

  /// Fase.
  final FaseConfirmar fase;

  /// Respuesta del backend.
  final RespuestaConfirmacion? respuesta;

  /// Error técnico o de validación.
  final Failure? error;

  /// `true` si el cliente ya puede reseñar.
  bool get puedeResenar =>
      respuesta?.trabajoId != null &&
      (respuesta!.resultado == ResultadoConfirmacion.confirmado ||
          respuesta!.resultado == ResultadoConfirmacion.yaConfirmado);

  @override
  List<Object?> get props => [fase, respuesta, error];
}

/// Lógica de la pantalla web del cliente: confirmar y luego reseñar.
class ConfirmarServicioCubit extends Cubit<ConfirmarState> {
  /// Crea el cubit.
  ConfirmarServicioCubit({
    required ConfirmarServicio confirmar,
    required PublicarResena resenar,
  }) : _confirmar = confirmar,
       _resenar = resenar,
       super(const ConfirmarState());

  final ConfirmarServicio _confirmar;
  final PublicarResena _resenar;

  /// Confirma con el token del QR.
  Future<void> conToken(String token) =>
      _ejecutar(() => _confirmar.conToken(token));

  /// Confirma con slug + OTP.
  Future<void> conOtp(String slug, String otp) =>
      _ejecutar(() => _confirmar.conOtp(slug: slug, otp: otp));

  Future<void> _ejecutar(
    Future<Result<RespuestaConfirmacion>> Function() accion,
  ) async {
    if (state.fase == FaseConfirmar.enviando) return;
    emit(const ConfirmarState(fase: FaseConfirmar.enviando));
    switch (await accion()) {
      case Ok(:final value):
        emit(ConfirmarState(fase: FaseConfirmar.resuelto, respuesta: value));
      case Err(:final failure):
        emit(ConfirmarState(error: failure));
    }
  }

  /// Publica la reseña del trabajo recién confirmado.
  Future<void> resenar({required int estrellas, String? comentario}) async {
    final trabajoId = state.respuesta?.trabajoId;
    if (!state.puedeResenar || trabajoId == null) return;
    final r = await _resenar(
      trabajoId: trabajoId,
      calificacion: estrellas,
      comentario: comentario,
    );
    emit(switch (r) {
      Ok() => ConfirmarState(
        fase: FaseConfirmar.resenado,
        respuesta: state.respuesta,
      ),
      Err(:final failure) => ConfirmarState(
        fase: FaseConfirmar.resuelto,
        respuesta: state.respuesta,
        error: failure,
      ),
    });
  }
}
