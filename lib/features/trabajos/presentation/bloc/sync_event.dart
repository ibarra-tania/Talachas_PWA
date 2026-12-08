part of 'sync_bloc.dart';

/// Eventos del [SyncBloc].
sealed class SyncEvent extends Equatable {
  const SyncEvent();

  @override
  List<Object?> get props => [];
}

/// Arranca la escucha de red y de la cola. Se envía una vez al crear el bloc.
final class SyncIniciado extends SyncEvent {
  /// Crea el evento.
  const SyncIniciado();
}

/// Solicita una pasada de sincronización (manual o automática).
final class SyncSolicitado extends SyncEvent {
  /// Crea el evento.
  const SyncSolicitado();
}

final class _RedCambio extends SyncEvent {
  const _RedCambio(this.red);

  final EstadoRed red;

  @override
  List<Object?> get props => [red];
}

final class _PendientesCambio extends SyncEvent {
  const _PendientesCambio(this.pendientes);

  final int pendientes;

  @override
  List<Object?> get props => [pendientes];
}
