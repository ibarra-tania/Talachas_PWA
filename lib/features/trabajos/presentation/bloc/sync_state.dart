part of 'sync_bloc.dart';

/// Fase del motor de sincronización.
enum FaseSync {
  /// Sin actividad.
  inactiva,

  /// Enviando la cola.
  sincronizando,

  /// La última pasada tuvo fallos (se reintentará con backoff).
  conErrores,
}

/// Estado observable de red + cola: alimenta el banner Offline/Online/Syncing.
final class SyncState extends Equatable {
  /// Crea el estado.
  const SyncState({
    this.red = EstadoRed.sinConexion,
    this.fase = FaseSync.inactiva,
    this.pendientes = 0,
    this.ultimoReporte,
    this.ultimaSync,
  });

  /// Conectividad efectiva.
  final EstadoRed red;

  /// Fase actual.
  final FaseSync fase;

  /// Trabajos en cola.
  final int pendientes;

  /// Resultado de la última pasada.
  final ReporteSync? ultimoReporte;

  /// Hora de la última pasada completada.
  final DateTime? ultimaSync;

  /// `true` mientras se envía.
  bool get sincronizando => fase == FaseSync.sincronizando;

  /// Copia con cambios.
  SyncState copyWith({
    EstadoRed? red,
    FaseSync? fase,
    int? pendientes,
    ReporteSync? ultimoReporte,
    DateTime? ultimaSync,
  }) =>
      SyncState(
        red: red ?? this.red,
        fase: fase ?? this.fase,
        pendientes: pendientes ?? this.pendientes,
        ultimoReporte: ultimoReporte ?? this.ultimoReporte,
        ultimaSync: ultimaSync ?? this.ultimaSync,
      );

  @override
  List<Object?> get props => [red, fase, pendientes, ultimoReporte, ultimaSync];
}
