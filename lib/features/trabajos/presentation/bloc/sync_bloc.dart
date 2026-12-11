import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/network/estado_red.dart';
import '../../../../core/network/servicio_conectividad.dart';
import '../../domain/entities/reporte_sync.dart';
import '../../domain/repositories/sync_queue_repository.dart';
import '../../domain/usecases/sincronizar_pendientes.dart';

part 'sync_event.dart';
part 'sync_state.dart';

/// Orquesta la sincronización offline en primer plano (HU-04).
///
/// * Escucha la conectividad real y, al pasar a **en línea**, dispara una
///   sincronización inmediata (objetivo: < 30 s tras recuperar señal).
/// * Escucha el tamaño de la cola para pintar el banner de pendientes.
/// * Reintenta periódicamente mientras haya pendientes y red.
/// * `droppable()` descarta solicitudes mientras ya hay una pasada en curso.
///
/// En segundo plano (app cerrada) el trabajo lo hace WorkManager con el
/// mismo caso de uso [SincronizarPendientes].
class SyncBloc extends Bloc<SyncEvent, SyncState> {
  /// Crea el bloc.
  SyncBloc({
    required ServicioConectividad red,
    required SyncQueueRepository cola,
    required SincronizarPendientes sincronizar,
    // Solo corre con red y pendientes, y la cola respeta el backoff de cada
    // elemento: revisar seguido no golpea al servidor, pero un corte breve
    // (cambio de datos a Wi-Fi) se recupera en segundos y no en medio minuto.
    this.intervaloReintento = const Duration(seconds: 10),
    DateTime Function()? reloj,
  }) : _red = red,
       _cola = cola,
       _sincronizar = sincronizar,
       _reloj = reloj ?? DateTime.now,
       super(const SyncState()) {
    on<SyncIniciado>(_onIniciado);
    on<_RedCambio>(_onRed);
    on<_PendientesCambio>(_onPendientes);
    on<SyncSolicitado>(_onSolicitado, transformer: droppable());
  }

  final ServicioConectividad _red;
  final SyncQueueRepository _cola;
  final SincronizarPendientes _sincronizar;
  final DateTime Function() _reloj;

  /// Periodo de reintento mientras haya pendientes.
  final Duration intervaloReintento;

  StreamSubscription<EstadoRed>? _subRed;
  StreamSubscription<int>? _subCola;
  Timer? _temporizador;

  Future<void> _onIniciado(SyncIniciado event, Emitter<SyncState> emit) async {
    _subRed ??= _red.cambios.listen((r) => add(_RedCambio(r)));
    _subCola ??= _cola.observarPendientes().listen((n) => add(_PendientesCambio(n)));
    _temporizador ??= Timer.periodic(intervaloReintento, (_) {
      if (state.red == EstadoRed.enLinea && state.pendientes > 0) add(const SyncSolicitado());
    });
    await _red.iniciar();
    // `cambios` solo emite cuando el estado CAMBIA. Si el servicio ya se evaluó
    // antes de que este bloc se suscribiera (main.dart lo inicia antes de
    // runApp), ese primer "en línea" se perdió: sincroniza con el estado actual.
    add(_RedCambio(_red.actual));
  }

  void _onRed(_RedCambio event, Emitter<SyncState> emit) {
    if (event.red == state.red) return;
    final recupero = state.red != EstadoRed.enLinea && event.red == EstadoRed.enLinea;
    emit(state.copyWith(red: event.red));
    if (recupero) add(const SyncSolicitado());
  }

  void _onPendientes(_PendientesCambio event, Emitter<SyncState> emit) {
    emit(state.copyWith(pendientes: event.pendientes));
  }

  Future<void> _onSolicitado(SyncSolicitado event, Emitter<SyncState> emit) async {
    if (state.red != EstadoRed.enLinea) return;
    emit(state.copyWith(fase: FaseSync.sincronizando));
    try {
      final reporte = await _sincronizar();
      emit(
        state.copyWith(
          fase: reporte.fallidos > 0 ? FaseSync.conErrores : FaseSync.inactiva,
          ultimoReporte: reporte,
          pendientes: reporte.restantes,
          ultimaSync: _reloj(),
        ),
      );
    } on Object {
      emit(state.copyWith(fase: FaseSync.conErrores));
    }
  }

  @override
  Future<void> close() async {
    _temporizador?.cancel();
    await _subRed?.cancel();
    await _subCola?.cancel();
    return super.close();
  }
}
