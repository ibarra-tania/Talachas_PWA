import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../domain/perfil_publico.dart';

/// Estado de la pantalla de perfil: `null` mientras carga (skeleton).
typedef PerfilVista = EstadoPerfil?;

/// Carga el perfil con SWR y lo refresca solo cuando un cliente confirma un
/// trabajo (Realtime Broadcast), sin recargar la página.
class PerfilCubit extends Cubit<PerfilVista> {
  /// Crea el cubit.
  PerfilCubit(this._repo) : super(null);

  final PerfilRepository _repo;
  StreamSubscription<EstadoPerfil>? _datos;
  StreamSubscription<void>? _vivo;

  /// Empieza a observar el perfil [slug].
  Future<void> cargar(String slug) async {
    await _datos?.cancel();
    _datos = _repo.observar(slug).listen(emit);
    _vivo ??= _repo.verificacionesEnVivo(slug).listen((_) => cargar(slug));
  }

  @override
  Future<void> close() async {
    await _datos?.cancel();
    await _vivo?.cancel();
    return super.close();
  }
}
