import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/error/result.dart';
import '../../../../core/ui/haptics.dart';
import '../../domain/entities/confirmacion_qr.dart';
import '../../domain/repositories/confirmacion_repository.dart';
import '../../domain/usecases/casos_confirmacion.dart';

/// Estado de la pantalla del QR (lado maestro).
sealed class QrState extends Equatable {
  const QrState();

  @override
  List<Object?> get props => [];
}

/// Generando el código.
final class QrCargando extends QrState {
  /// Crea el estado.
  const QrCargando();
}

/// QR vigente, esperando al cliente.
final class QrListo extends QrState {
  /// Crea el estado.
  const QrListo(this.confirmacion, this.restante);

  /// Código vigente.
  final ConfirmacionQr confirmacion;

  /// Tiempo restante de vigencia.
  final Duration restante;

  @override
  List<Object?> get props => [confirmacion, restante];
}

/// El cliente confirmó (llegó por Realtime).
final class QrConfirmado extends QrState {
  /// Crea el estado.
  const QrConfirmado(this.confirmadoEn);

  /// Hora de confirmación del servidor.
  final DateTime confirmadoEn;

  @override
  List<Object?> get props => [confirmadoEn];
}

/// El QR caducó sin usarse.
final class QrExpirado extends QrState {
  /// Crea el estado.
  const QrExpirado();
}

/// Error al generar.
final class QrError extends QrState {
  /// Crea el estado.
  const QrError(this.failure);

  /// Causa.
  final Failure failure;

  @override
  List<Object?> get props => [failure];
}

/// Genera el QR, lleva la cuenta regresiva de 48 h y escucha la confirmación
/// en tiempo real para celebrarla al instante (objetivo HU-05: < 2 s).
class QrConfirmacionCubit extends Cubit<QrState> {
  /// Crea el cubit.
  QrConfirmacionCubit({
    required GenerarQrConfirmacion generar,
    required ConfirmacionRepository repo,
    DateTime Function()? reloj,
  })  : _generar = generar,
        _repo = repo,
        _reloj = reloj ?? DateTime.now,
        super(const QrCargando());

  final GenerarQrConfirmacion _generar;
  final ConfirmacionRepository _repo;
  final DateTime Function() _reloj;
  Timer? _cuenta;
  StreamSubscription<DateTime>? _realtime;

  /// Genera (o rota) el código para [trabajoId] y empieza a escuchar.
  Future<void> iniciar(String trabajoId) async {
    emit(const QrCargando());
    await _detener();
    switch (await _generar(trabajoId)) {
      case Err(:final failure):
        emit(QrError(failure));
      case Ok(value: final conf):
        emit(QrListo(conf, conf.restante(_reloj())));
        _realtime = _repo.observarConfirmacion(trabajoId).listen((fecha) {
          _cuenta?.cancel();
          unawaited(Haptics.exito());
          emit(QrConfirmado(fecha));
        });
        _cuenta = Timer.periodic(const Duration(seconds: 1), (_) {
          if (state is! QrListo) return;
          if (conf.expirada(_reloj())) {
            _cuenta?.cancel();
            emit(const QrExpirado());
          } else {
            emit(QrListo(conf, conf.restante(_reloj())));
          }
        });
    }
  }

  Future<void> _detener() async {
    _cuenta?.cancel();
    await _realtime?.cancel();
  }

  @override
  Future<void> close() async {
    await _detener();
    return super.close();
  }
}
