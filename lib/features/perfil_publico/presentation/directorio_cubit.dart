import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../domain/perfil_publico.dart';

/// Estado del directorio público.
final class DirectorioState extends Equatable {
  /// Crea el estado.
  const DirectorioState({
    this.maestros = const [],
    this.oficio,
    this.colonia = '',
    this.cargando = true,
    this.cargandoMas = false,
    this.hayMas = true,
    this.sinConexion = false,
  });

  /// Resultados acumulados (paginados).
  final List<PerfilPublico> maestros;

  /// Filtro de oficio (null = todos).
  final String? oficio;

  /// Filtro de colonia.
  final String colonia;

  /// Primera página en camino (muestra esqueletos).
  final bool cargando;

  /// Página siguiente en camino.
  final bool cargandoMas;

  /// Quedan resultados por pedir.
  final bool hayMas;

  /// La última consulta falló por red.
  final bool sinConexion;

  /// Copia con cambios. [oficio] se pasa explícito para poder volver a null.
  DirectorioState copyWith({
    List<PerfilPublico>? maestros,
    String? Function()? oficio,
    String? colonia,
    bool? cargando,
    bool? cargandoMas,
    bool? hayMas,
    bool? sinConexion,
  }) => DirectorioState(
    maestros: maestros ?? this.maestros,
    oficio: oficio == null ? this.oficio : oficio(),
    colonia: colonia ?? this.colonia,
    cargando: cargando ?? this.cargando,
    cargandoMas: cargandoMas ?? this.cargandoMas,
    hayMas: hayMas ?? this.hayMas,
    sinConexion: sinConexion ?? this.sinConexion,
  );

  @override
  List<Object?> get props => [
    maestros,
    oficio,
    colonia,
    cargando,
    cargandoMas,
    hayMas,
    sinConexion,
  ];
}

/// Búsqueda pública paginada (20 por página, RPC `buscar_maestros`).
///
/// Las respuestas que llegan tarde de una búsqueda anterior se descartan con
/// un número de consulta, así escribir rápido nunca mezcla resultados.
class DirectorioCubit extends Cubit<DirectorioState> {
  /// Crea el cubit.
  DirectorioCubit(this._repo) : super(const DirectorioState());

  final PerfilRepository _repo;

  /// Tamaño de página (coincide con la RPC).
  static const porPagina = 20;

  int _pagina = 0;
  int _consulta = 0;

  /// Nueva búsqueda desde la primera página.
  Future<void> buscar({String? oficio, String colonia = ''}) async {
    final n = ++_consulta;
    _pagina = 0;
    emit(DirectorioState(oficio: oficio, colonia: colonia.trim()));
    try {
      final r = await _repo.buscar(
        oficio: oficio,
        colonia: colonia.trim(),
        pagina: 0,
      );
      if (n != _consulta || isClosed) return;
      emit(
        state.copyWith(
          maestros: r,
          cargando: false,
          hayMas: r.length == porPagina,
        ),
      );
    } on Object {
      if (n != _consulta || isClosed) return;
      emit(state.copyWith(cargando: false, hayMas: false, sinConexion: true));
    }
  }

  /// Siguiente página (scroll infinito).
  Future<void> masResultados() async {
    if (state.cargando || state.cargandoMas || !state.hayMas) return;
    final n = _consulta;
    emit(state.copyWith(cargandoMas: true));
    try {
      final r = await _repo.buscar(
        oficio: state.oficio,
        colonia: state.colonia,
        pagina: _pagina + 1,
      );
      if (n != _consulta || isClosed) return;
      _pagina++;
      emit(
        state.copyWith(
          maestros: [...state.maestros, ...r],
          cargandoMas: false,
          hayMas: r.length == porPagina,
        ),
      );
    } on Object {
      if (n != _consulta || isClosed) return;
      emit(state.copyWith(cargandoMas: false, sinConexion: true));
    }
  }
}
