import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/error/failures.dart';
import '../../../core/error/result.dart';
import '../data/cuenta_repository.dart';
import '../domain/direccion.dart';

/// Estado de la lista de direcciones.
class DireccionesState extends Equatable {
  /// Crea el estado.
  const DireccionesState({
    this.cargando = true,
    this.direcciones = const [],
    this.error,
  });

  /// Primera carga en curso.
  final bool cargando;

  /// Direcciones (la predeterminada primero).
  final List<Direccion> direcciones;

  /// Fallo de la última carga (la lista anterior se conserva).
  final Failure? error;

  @override
  List<Object?> get props => [cargando, direcciones, error];
}

/// Lista, alta, edición, borrado y predeterminada de direcciones.
///
/// Las operaciones devuelven el [Result] para que la pantalla muestre el
/// aviso; la lista se recarga del servidor, que es quien decide cuál queda
/// como predeterminada.
class DireccionesCubit extends Cubit<DireccionesState> {
  /// Crea el cubit.
  DireccionesCubit(this._repo) : super(const DireccionesState());

  final CuentaRepository _repo;

  /// Carga (o recarga) la lista.
  Future<void> cargar() async {
    final r = await _repo.direcciones();
    if (isClosed) return;
    emit(switch (r) {
      Ok(:final value) => DireccionesState(cargando: false, direcciones: value),
      Err(:final failure) => DireccionesState(
        cargando: false,
        direcciones: state.direcciones,
        error: failure,
      ),
    });
  }

  /// Crea o actualiza.
  Future<Result<Direccion>> guardar(Direccion d) async {
    final r = await _repo.guardarDireccion(d);
    if (r.isOk) await cargar();
    return r;
  }

  /// Borra.
  Future<Result<void>> borrar(String id) async {
    final r = await _repo.borrarDireccion(id);
    if (r.isOk) await cargar();
    return r;
  }

  /// Marca como predeterminada.
  Future<Result<void>> predeterminar(String id) async {
    final r = await _repo.marcarPredeterminada(id);
    if (r.isOk) await cargar();
    return r;
  }
}
